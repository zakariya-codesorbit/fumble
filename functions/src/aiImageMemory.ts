import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { randomUUID } from "crypto";

const db = admin.firestore();
const bucket = () => admin.storage().bucket();

/** Fal.ai API key — configured via: firebase functions:secrets:set FAL_KEY */
export const falKey = defineSecret("FAL_KEY");

/** Backend-controlled cost (never trust the client). */
export const IMAGE_GENERATION_TOKEN_COST = 10;

/** fal-ai/flux-pro/kontext/multi — supports multiple reference image URLs. */
const FAL_MODEL_ID = "fal-ai/flux-pro/kontext/multi";
const FAL_ENDPOINT = `https://fal.run/${FAL_MODEL_ID}`;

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

function formatEncounterMeta(data: FirebaseFirestore.DocumentData): string {
  const parts: string[] = [];
  const place = String(data.fumblePlace ?? "").trim();
  if (place) parts.push(`Location: ${place}`);
  const fumbledAt = data.fumbledAt;
  if (fumbledAt && typeof fumbledAt.toDate === "function") {
    const d: Date = fumbledAt.toDate();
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

function buildImagePrompt(input: {
  memory: string;
  meta: string;
  ownerName: string;
  peerName: string;
  extraHint?: string;
}): string {
  const memory = input.memory.trim();
  const meta = input.meta.trim();
  const hint = (input.extraHint ?? "").trim();
  return [
    "Create a single realistic cinematic photograph that recreates a real-life encounter between two people.",
    `Image 1 is the identity reference for ${input.ownerName} — preserve their exact facial features, hairstyle, and likeness.`,
    `Image 2 is the identity reference for ${input.peerName} — preserve their exact facial features, hairstyle, and likeness.`,
    "Both people must appear naturally in the same scene together.",
    `Encounter memory to depict: ${memory}`,
    meta ? `Encounter context: ${meta}.` : "",
    hint ? `Additional creative direction from the user: ${hint}` : "",
    "Natural lighting, authentic body language, photorealistic detail.",
    "Do not invent unrelated storylines. Do not add text overlays or watermarks.",
  ]
    .filter(Boolean)
    .join(" ");
}

async function assertConnectionAccess(
  uid: string,
  peerUid: string
): Promise<FirebaseFirestore.DocumentData> {
  const peer = peerUid.trim();
  if (!peer || peer === uid) {
    throw new HttpsError("invalid-argument", "Invalid peerUid.");
  }
  const snap = await db
    .collection("users")
    .doc(uid)
    .collection("connections")
    .doc(peer)
    .get();
  if (!snap.exists) {
    throw new HttpsError(
      "permission-denied",
      "You do not have access to this encounter."
    );
  }
  return snap.data()!;
}

async function callFalGenerate(params: {
  apiKey: string;
  prompt: string;
  imageUrls: string[];
}): Promise<{ imageUrl: string; seed?: number }> {
  const response = await fetch(FAL_ENDPOINT, {
    method: "POST",
    headers: {
      Authorization: `Key ${params.apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      prompt: params.prompt,
      image_urls: params.imageUrls,
      aspect_ratio: "3:4",
      num_images: 1,
      output_format: "jpeg",
      safety_tolerance: "2",
    }),
  });

  if (!response.ok) {
    const body = await response.text().catch(() => "");
    console.error("Fal.ai error", response.status, body.slice(0, 500));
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
      metadata: {
        purpose: "aiImageMemory",
      },
    },
    resumable: false,
  });
  // Signed long-lived download via Firebase download token.
  const token = randomUUID();
  await file.setMetadata({
    metadata: {
      firebaseStorageDownloadTokens: token,
      purpose: "aiImageMemory",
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

/**
 * Generate an AI Image Memory for a Fumbled connection.
 * Auth + encounter ownership + token reservation are enforced server-side.
 */
export const generateAiImageMemory = onCall(
  {
    enforceAppCheck: false,
    secrets: [falKey],
    timeoutSeconds: 300,
    memory: "1GiB",
  },
  async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const extraHint = String(request.data?.extraHint ?? "").trim().slice(0, 500);

    const connection = await assertConnectionAccess(uid, peerUid);
    const memory = String(connection.note ?? "").trim();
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
    const peerPhoto = connection.photoUrl;

    if (!isHttpUrl(ownerPhoto) || !isHttpUrl(peerPhoto)) {
      throw new HttpsError(
        "failed-precondition",
        "Both people need cloud profile photos before AI image generation."
      );
    }

    const generationId = randomUUID();
    const generationRef = db
      .collection("users")
      .doc(uid)
      .collection("connections")
      .doc(peerUid)
      .collection("aiImageGenerations")
      .doc(generationId);

    // Atomically reserve tokens + create job (prevents double-spend).
    await db.runTransaction(async (tx) => {
      const userRef = db.collection("users").doc(uid);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        throw new HttpsError("not-found", "User profile missing.");
      }
      const rawCoins = userSnap.data()?.aiCoins;
      const hasAiCoinsField = rawCoins !== undefined && rawCoins !== null;
      // Existing users created before aiCoins may have no field. Flutter showed
      // a client-side default of 100; seed once so server balance matches.
      const DEFAULT_AI_COINS = 100;
      const coins = hasAiCoinsField
        ? Number(rawCoins)
        : DEFAULT_AI_COINS;
      console.info("generateAiImageMemory token check", {
        uid,
        peerUid,
        rawAiCoins: rawCoins ?? null,
        parsedCoins: coins,
        cost: IMAGE_GENERATION_TOKEN_COST,
        hasAiCoinsField,
        seededDefault: !hasAiCoinsField,
      });
      if (!Number.isFinite(coins) || coins < IMAGE_GENERATION_TOKEN_COST) {
        console.warn("generateAiImageMemory insufficient coins", {
          uid,
          peerUid,
          rawAiCoins: rawCoins ?? null,
          parsedCoins: coins,
          cost: IMAGE_GENERATION_TOKEN_COST,
        });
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
        peerUid,
        encounterPath: `users/${uid}/connections/${peerUid}`,
        status: "pending" satisfies GenerationStatus,
        tokenCost: IMAGE_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
        memorySnapshot: memory,
        extraHint: extraHint || null,
        encounterMeta: formatEncounterMeta(connection),
        ownerPhotoUrl: ownerPhoto,
        peerPhotoUrl: peerPhoto,
        refunded: false,
        locked: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    const prompt = buildImagePrompt({
      memory,
      meta: formatEncounterMeta(connection),
      ownerName: String(owner.name ?? "Person A"),
      peerName: String(connection.name ?? "Person B"),
      extraHint,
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
        imageUrls: [ownerPhoto, peerPhoto],
      });

      const storagePath =
        `users/${uid}/connections/${peerUid}/aiImages/${generationId}.jpg`;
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
          // Never store Fal temporary URL long-term as the sole reference.
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          completedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      return {
        generationId,
        status: "succeeded",
        imageUrl: stored.downloadUrl,
        tokenCost: IMAGE_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
      };
    } catch (error) {
      console.error("generateAiImageMemory failed", error);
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

/**
 * Lock a successfully generated AI image as the encounter's selected memory.
 * Writes the locked reference onto both users' connection docs (Admin SDK).
 */
export const lockAiImageMemory = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const generationId = String(request.data?.generationId ?? "").trim();
    if (!generationId) {
      throw new HttpsError("invalid-argument", "generationId is required.");
    }

    await assertConnectionAccess(uid, peerUid);

    const generationRef = db
      .collection("users")
      .doc(uid)
      .collection("connections")
      .doc(peerUid)
      .collection("aiImageGenerations")
      .doc(generationId);
    const genSnap = await generationRef.get();
    if (!genSnap.exists) {
      throw new HttpsError("not-found", "Generation not found.");
    }
    const gen = genSnap.data()!;
    if (gen.ownerUid !== uid || gen.peerUid !== peerUid) {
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
    const lockedFields = {
      aiImageUrl: imageUrl,
      aiImageStoragePath: storagePath,
      aiImageGenerationId: generationId,
      aiImageLockedAt: now,
      updatedAt: now,
    };

    const batch = db.batch();
    batch.set(
      db.collection("users").doc(uid).collection("connections").doc(peerUid),
      lockedFields,
      { merge: true }
    );
    batch.set(
      db.collection("users").doc(peerUid).collection("connections").doc(uid),
      lockedFields,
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
      locked: true,
    };
  }
);

/**
 * Read generation status for the caller's own job.
 */
export const getAiImageGenerationStatus = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const generationId = String(request.data?.generationId ?? "").trim();
    if (!generationId) {
      throw new HttpsError("invalid-argument", "generationId is required.");
    }
    await assertConnectionAccess(uid, peerUid);

    const snap = await db
      .collection("users")
      .doc(uid)
      .collection("connections")
      .doc(peerUid)
      .collection("aiImageGenerations")
      .doc(generationId)
      .get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Generation not found.");
    }
    const data = snap.data()!;
    if (data.ownerUid !== uid) {
      throw new HttpsError("permission-denied", "Not your generation.");
    }
    return {
      generationId,
      status: data.status,
      imageUrl: data.imageUrl ?? null,
      locked: data.locked === true,
      tokenCost: data.tokenCost ?? IMAGE_GENERATION_TOKEN_COST,
      modelId: data.modelId ?? FAL_MODEL_ID,
      errorMessage: data.errorMessage ?? null,
    };
  }
);
