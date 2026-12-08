import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { randomUUID } from "crypto";
import { falKey, IMAGE_GENERATION_TOKEN_COST } from "./aiImageMemory";

const db = admin.firestore();
const bucket = () => admin.storage().bucket();

/**
 * Fal FLUX.1 Kontext [max] — single reference image (Fumbler's profile photo).
 * Half Fumble has no second person; do not use the multi endpoint.
 */
const FAL_MODEL_ID = "fal-ai/flux-pro/kontext/max";
const FAL_ENDPOINT = `https://fal.run/${FAL_MODEL_ID}`;
const FAL_GUIDANCE_SCALE = 4.5;

/**
 * Exact approved Half Fumble hidden image prompt (V1).
 * Do not rewrite, shorten, or alter.
 */
const HIDDEN_HALF_FUMBLE_IMAGE_PROMPT =
  "Using the FUMBLER's supplied reference photograph, generate a natural, pleasant, photorealistic image of the FUMBLER at the recorded encounter location. Preserve the FUMBLER's recognizable identity and appearance. Place them naturally in the environment described by the FUMBLER. The image should feel authentic, warm, and memorable. Do not generate another person or invent another person's identity. Photorealistic.";

type GenerationStatus =
  | "pending"
  | "running"
  | "succeeded"
  | "failed"
  | "refunded";

function requireAuth(request: { auth?: { uid: string } }): string {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Authentication required.");
  }
  return request.auth.uid;
}

function isHttpUrl(value: unknown): value is string {
  if (typeof value !== "string") return false;
  const v = value.trim();
  return v.startsWith("https://") || v.startsWith("http://");
}

function formatHalfMeta(data: FirebaseFirestore.DocumentData): string {
  const parts: string[] = [];
  const place = String(data.meetingLocation ?? "").trim();
  if (place) parts.push(`Location: ${place}`);
  const meetingDate = data.meetingDate;
  if (meetingDate && typeof meetingDate.toDate === "function") {
    const d: Date = meetingDate.toDate();
    parts.push(
      `Date: ${d.toLocaleDateString("en-US", {
        year: "numeric",
        month: "long",
        day: "numeric",
      })}`
    );
    parts.push(
      `Time: ${d.toLocaleTimeString("en-US", {
        hour: "2-digit",
        minute: "2-digit",
      })}`
    );
  }
  return parts.join(". ");
}

/**
 * Prompt = encounter memory (+ location meta) + exact hidden instructions.
 * Identity comes from image_url (Fumbler's profile photo) — never invent a peer.
 */
function buildHalfFumbleImagePrompt(input: {
  memory: string;
  meta: string;
  fumblerName: string;
}): string {
  const memory = input.memory.trim();
  const meta = input.meta.trim();
  const fumbler = input.fumblerName.trim() || "the Fumbler";
  return [
    `Use the reference photograph ONLY as the identity for ${fumbler}.`,
    "Keep face shape, eyes, nose, mouth, skin tone, age, hairline, hairstyle, glasses, and facial hair EXACTLY as in the reference.",
    "Show ONLY this one person — do not generate, invent, or imply any other person's appearance or identity.",
    "Do not reconstruct a detailed invented event sequence; evoke the memory through the person in the setting.",
    `Encounter memory to depict: ${memory}`,
    meta ? `Encounter context: ${meta}.` : "",
    HIDDEN_HALF_FUMBLE_IMAGE_PROMPT,
  ]
    .filter(Boolean)
    .join(" ");
}

async function assertHalfFumbleOwner(
  uid: string,
  halfFumbleId: string
): Promise<FirebaseFirestore.DocumentData> {
  const id = halfFumbleId.trim();
  if (!id) {
    throw new HttpsError("invalid-argument", "halfFumbleId is required.");
  }
  const snap = await db
    .collection("users")
    .doc(uid)
    .collection("halfFumbles")
    .doc(id)
    .get();
  if (!snap.exists) {
    throw new HttpsError(
      "permission-denied",
      "You do not have access to this Half Fumble."
    );
  }
  const data = snap.data()!;
  if (String(data.inviterUserId ?? "").trim() !== uid) {
    throw new HttpsError(
      "permission-denied",
      "You do not have access to this Half Fumble."
    );
  }
  return data;
}

async function callFalGenerate(params: {
  apiKey: string;
  prompt: string;
  imageUrl: string;
}): Promise<{ imageUrl: string; seed?: number }> {
  const response = await fetch(FAL_ENDPOINT, {
    method: "POST",
    headers: {
      Authorization: `Key ${params.apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      prompt: params.prompt,
      image_url: params.imageUrl,
      aspect_ratio: "16:9",
      num_images: 1,
      output_format: "jpeg",
      safety_tolerance: "2",
      guidance_scale: FAL_GUIDANCE_SCALE,
      enhance_prompt: false,
    }),
  });

  if (!response.ok) {
    const body = await response.text().catch(() => "");
    console.error("Fal.ai half-fumble error", response.status, body.slice(0, 500));
    const lower = body.toLowerCase();
    if (
      response.status === 401 ||
      response.status === 403 ||
      lower.includes("exhausted balance") ||
      lower.includes("user is locked")
    ) {
      throw new HttpsError(
        "failed-precondition",
        "AI image generation is temporarily unavailable. Our image provider has no credit left — please try again later."
      );
    }
    throw new HttpsError(
      "internal",
      "Image generation failed. Please try again."
    );
  }

  const json = (await response.json()) as {
    images?: Array<{ url?: string }>;
    seed?: number;
  };
  const imageUrl = json.images?.[0]?.url?.trim() ?? "";
  if (!imageUrl) {
    throw new HttpsError("internal", "Image generation returned no image.");
  }
  return { imageUrl, seed: json.seed };
}

async function copyRemoteImageToStorage(params: {
  sourceUrl: string;
  storagePath: string;
}): Promise<{ downloadUrl: string; contentType: string }> {
  const res = await fetch(params.sourceUrl);
  if (!res.ok) {
    throw new HttpsError("internal", "Could not download generated image.");
  }
  const contentType = res.headers.get("content-type") || "image/jpeg";
  const buffer = Buffer.from(await res.arrayBuffer());
  const file = bucket().file(params.storagePath);
  await file.save(buffer, {
    metadata: {
      contentType,
      metadata: { purpose: "halfFumbleAiImageMemory" },
    },
    resumable: false,
  });
  const token = randomUUID();
  await file.setMetadata({
    metadata: {
      firebaseStorageDownloadTokens: token,
      purpose: "halfFumbleAiImageMemory",
    },
  });
  const encoded = encodeURIComponent(params.storagePath);
  const downloadUrl =
    `https://firebasestorage.googleapis.com/v0/b/${bucket().name}/o/` +
    `${encoded}?alt=media&token=${token}`;
  return { downloadUrl, contentType };
}

async function refundTokens(params: {
  uid: string;
  amount: number;
  generationRef: FirebaseFirestore.DocumentReference;
  reason: string;
}): Promise<void> {
  await db.runTransaction(async (tx) => {
    const genSnap = await tx.get(params.generationRef);
    if (!genSnap.exists) return;
    const gen = genSnap.data()!;
    if (gen.refunded === true) return;
    if (gen.status === "succeeded" || gen.status === "refunded") return;

    const userRef = db.collection("users").doc(params.uid);
    const userSnap = await tx.get(userRef);
    const coins = Number(userSnap.data()?.aiCoins ?? 0);
    tx.update(userRef, {
      aiCoins: coins + params.amount,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(params.generationRef, {
      status: "refunded" satisfies GenerationStatus,
      refunded: true,
      refundReason: params.reason,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
}

async function lockSucceededGeneration(params: {
  uid: string;
  halfFumbleId: string;
  generationId: string;
}): Promise<{
  ok: true;
  generationId: string;
  imageUrl: string;
  storagePath: string;
  locked: true;
}> {
  const { uid, halfFumbleId, generationId } = params;
  await assertHalfFumbleOwner(uid, halfFumbleId);

  const generationRef = db
    .collection("users")
    .doc(uid)
    .collection("halfFumbles")
    .doc(halfFumbleId)
    .collection("aiImageGenerations")
    .doc(generationId);
  const genSnap = await generationRef.get();
  if (!genSnap.exists) {
    throw new HttpsError("not-found", "Generation not found.");
  }
  const gen = genSnap.data()!;
  if (gen.ownerUid !== uid || gen.halfFumbleId !== halfFumbleId) {
    throw new HttpsError("permission-denied", "Not your generation.");
  }
  if (gen.status !== "succeeded") {
    throw new HttpsError(
      "failed-precondition",
      "Only a completed generation can be locked."
    );
  }
  const imageUrl = String(gen.imageUrl ?? "").trim();
  const storagePath = String(gen.storagePath ?? "").trim();
  if (!imageUrl || !storagePath) {
    throw new HttpsError(
      "failed-precondition",
      "Generation has no stored image."
    );
  }

  const now = admin.firestore.FieldValue.serverTimestamp();
  const halfRef = db
    .collection("users")
    .doc(uid)
    .collection("halfFumbles")
    .doc(halfFumbleId);

  const batch = db.batch();
  batch.set(
    halfRef,
    {
      aiImageUrl: imageUrl,
      aiImageStoragePath: storagePath,
      aiImageGenerationId: generationId,
      aiImageLockedAt: now,
      updatedAt: now,
    },
    { merge: true }
  );
  batch.set(
    generationRef,
    {
      locked: true,
      lockedAt: now,
      updatedAt: now,
    },
    { merge: true }
  );
  await batch.commit();

  return {
    ok: true,
    generationId,
    imageUrl,
    storagePath,
    locked: true,
  };
}

/**
 * Generate an AI Image Memory for a Half Fumble.
 * Uses ONLY the Fumbler's (owner) profile photo — never invents the invitee.
 */
export const generateHalfFumbleAiImageMemory = onCall(
  {
    invoker: "public",
    enforceAppCheck: false,
    secrets: [falKey],
    timeoutSeconds: 300,
    memory: "1GiB",
  },
  async (request) => {
    const uid = requireAuth(request);
    const halfFumbleId = String(request.data?.halfFumbleId ?? "").trim();
    const mode = String(request.data?.mode ?? "").trim().toLowerCase();
    if (mode === "lock") {
      const generationId = String(request.data?.generationId ?? "").trim();
      if (!generationId) {
        throw new HttpsError("invalid-argument", "generationId is required.");
      }
      return lockSucceededGeneration({ uid, halfFumbleId, generationId });
    }

    const half = await assertHalfFumbleOwner(uid, halfFumbleId);
    const memory = String(half.personalNote ?? "").trim();
    if (memory.length < 8) {
      throw new HttpsError(
        "failed-precondition",
        "Record a memory before generating an AI image."
      );
    }

    const ownerSnap = await db.collection("users").doc(uid).get();
    if (!ownerSnap.exists) {
      throw new HttpsError("not-found", "User profile missing.");
    }
    const owner = ownerSnap.data()!;
    const ownerPhoto = owner.photoUrl;
    if (!isHttpUrl(ownerPhoto)) {
      throw new HttpsError(
        "failed-precondition",
        "Add a profile photo before generating a Half Fumble AI image."
      );
    }

    const generationId = randomUUID();
    const generationRef = db
      .collection("users")
      .doc(uid)
      .collection("halfFumbles")
      .doc(halfFumbleId)
      .collection("aiImageGenerations")
      .doc(generationId);

    await db.runTransaction(async (tx) => {
      const userRef = db.collection("users").doc(uid);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        throw new HttpsError("not-found", "User profile missing.");
      }
      const rawCoins = userSnap.data()?.aiCoins;
      const hasAiCoinsField = rawCoins !== undefined && rawCoins !== null;
      const DEFAULT_AI_COINS = 100;
      const coins = hasAiCoinsField ? Number(rawCoins) : DEFAULT_AI_COINS;
      if (!Number.isFinite(coins) || coins < IMAGE_GENERATION_TOKEN_COST) {
        throw new HttpsError(
          "failed-precondition",
          `Not enough AI coins for image generation. balance=${Number.isFinite(coins) ? coins : 0} cost=${IMAGE_GENERATION_TOKEN_COST}`
        );
      }
      tx.update(userRef, {
        aiCoins: coins - IMAGE_GENERATION_TOKEN_COST,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.set(generationRef, {
        generationId,
        ownerUid: uid,
        halfFumbleId,
        encounterPath: `users/${uid}/halfFumbles/${halfFumbleId}`,
        status: "pending" satisfies GenerationStatus,
        tokenCost: IMAGE_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
        memorySnapshot: memory,
        encounterMeta: formatHalfMeta(half),
        ownerPhotoUrl: ownerPhoto,
        refunded: false,
        locked: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    const prompt = buildHalfFumbleImagePrompt({
      memory,
      meta: formatHalfMeta(half),
      fumblerName: String(owner.name ?? "Fumbler"),
    });

    try {
      await generationRef.set(
        {
          status: "running" satisfies GenerationStatus,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      const fal = await callFalGenerate({
        apiKey: falKey.value(),
        prompt,
        imageUrl: ownerPhoto,
      });

      const storagePath =
        `users/${uid}/halfFumbles/${halfFumbleId}/aiImages/${generationId}.jpg`;
      const stored = await copyRemoteImageToStorage({
        sourceUrl: fal.imageUrl,
        storagePath,
      });

      await generationRef.set(
        {
          status: "succeeded" satisfies GenerationStatus,
          imageUrl: stored.downloadUrl,
          storagePath,
          falSeed: fal.seed ?? null,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          completedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      // Auto-lock onto the Half Fumble doc (same UX as full Fumble Generate).
      const locked = await lockSucceededGeneration({
        uid,
        halfFumbleId,
        generationId,
      });

      return {
        generationId,
        status: "succeeded",
        imageUrl: locked.imageUrl,
        storagePath: locked.storagePath,
        locked: true,
        tokenCost: IMAGE_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
      };
    } catch (error) {
      console.error("generateHalfFumbleAiImageMemory failed", error);
      await refundTokens({
        uid,
        amount: IMAGE_GENERATION_TOKEN_COST,
        generationRef,
        reason: "generation_failed",
      });
      if (error instanceof HttpsError) throw error;
      throw new HttpsError(
        "internal",
        "Image generation failed. Tokens were refunded."
      );
    }
  }
);
