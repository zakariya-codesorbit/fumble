import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { randomUUID } from "crypto";
import { falKey } from "./aiImageMemory";
import { VIDEO_GENERATION_TOKEN_COST } from "./aiVideoMemory";
import { assertMeaningfulAiPrompt } from "./aiPromptValidation";
import {
  buildSpokenDialogueLine,
  ensureOwnerKlingVoiceId,
} from "./voiceDialogue";

const db = admin.firestore();
const bucket = () => admin.storage().bucket();

/**
 * Kling 4.0 reference-to-video — first image = start frame;
 * additional images = identity/style elements.
 * Supports voice_ids (@Voice1) with profile/gallery stills (no video element required).
 */
const FAL_MODEL_ID = "kling/v4/reference-to-video";
const FAL_QUEUE_BASE = `https://queue.fal.run/${FAL_MODEL_ID}`;
const VIDEO_DURATION_SECONDS = 8;
const VIDEO_ASPECT_RATIO = "9:16";
const FAL_VIDEO_PROMPT_MAX_CHARS = 8000;
const MIN_PROMPT_CHARS = 8;
const MAX_SOURCE_IMAGES = 6;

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

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function assertOwnedWait2Urls(uid: string, urls: string[]): string[] {
  const cleaned: string[] = [];
  const enc = encodeURIComponent(`users/${uid}/wait2/`);
  const plain = `users/${uid}/wait2/`;
  for (const raw of urls) {
    if (!isHttpUrl(raw)) {
      throw new HttpsError("invalid-argument", "Invalid media URL.");
    }
    const url = raw.trim();
    if (!url.includes(enc) && !url.includes(plain)) {
      throw new HttpsError(
        "permission-denied",
        "Media must belong to your Wait 2 gallery uploads."
      );
    }
    cleaned.push(url);
  }
  return cleaned;
}

function buildWait2VideoPrompt(
  prompt: string,
  spokenLine?: string | null
): string {
  const story = prompt.trim();
  const spoken = (spokenLine ?? "").trim();
  const hasDialogue = spoken.length > 0;
  const audioRule = hasDialogue
    ? `Audio: @Element1 speaks using @Voice1, saying exactly: "${spoken}". Keep ambient sound under the dialogue. Lip-sync the speaker. No robotic voices or SFX spam.`
    : "Natural motion and ambient audio. Do not invent unrelated events.";
  const prefix = [
    "Generate one 8s photorealistic 9:16 vertical portrait video that continues the start image as the first frame.",
    "Keep the entire shot in a tall phone frame (portrait), never landscape. Compose motion for upright vertical viewing.",
    "Use the user's story to drive motion, mood, and pacing. Keep subjects consistent with reference images.",
    audioRule,
    "No text overlays or watermarks.",
    "Priority: visual continuity with uploaded media → story accuracy → natural motion.",
  ].join(" ");
  const suffix = " Final: continue from the start image in 9:16 portrait and tell the story.";
  const fixed = prefix.length + suffix.length + " Story: ".length;
  const budget = Math.max(60, FAL_VIDEO_PROMPT_MAX_CHARS - fixed);
  const clipped =
    story.length > budget ? `${story.slice(0, budget - 1)}…` : story;
  const out = `${prefix} Story: ${clipped}${suffix}`;
  return out.length <= FAL_VIDEO_PROMPT_MAX_CHARS
    ? out
    : out.slice(0, FAL_VIDEO_PROMPT_MAX_CHARS);
}

async function callFalVideoGenerate(params: {
  apiKey: string;
  prompt: string;
  startImageUrl: string;
  elementImageUrls: string[];
  /** Kling create-voice id → voice_ids[0] = @Voice1 (caller). */
  ownerVoiceId?: string | null;
}): Promise<{ videoUrl: string; requestId?: string }> {
  const voiceId = (params.ownerVoiceId ?? "").trim();
  const elements = params.elementImageUrls.map((url, index) => {
    const el: Record<string, unknown> = {
      frontal_image_url: url,
      reference_image_urls: [url],
    };
    if (index === 0 && voiceId) {
      el.voice_id = voiceId;
    }
    return el;
  });

  const body: Record<string, unknown> = {
    prompt: params.prompt,
    start_image_url: params.startImageUrl,
    elements,
    duration: VIDEO_DURATION_SECONDS,
    aspect_ratio: VIDEO_ASPECT_RATIO,
    resolution: "1080p",
  };
  if (voiceId) {
    body.voice_ids = [voiceId];
  }

  const submitRes = await fetch(FAL_QUEUE_BASE, {
    method: "POST",
    headers: {
      Authorization: `Key ${params.apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });

  if (!submitRes.ok) {
    const body = await submitRes.text().catch(() => "");
    console.error("Fal Wait2 video submit error", submitRes.status, body.slice(0, 800));
    const lower = body.toLowerCase();
    if (
      submitRes.status === 401 ||
      submitRes.status === 403 ||
      lower.includes("exhausted balance") ||
      lower.includes("user is locked")
    ) {
      throw new HttpsError(
        "failed-precondition",
        "AI video generation is temporarily unavailable. Our video provider has no credit left — please try again later."
      );
    }
    throw new HttpsError("internal", "Video generation failed. Please try again.");
  }

  const submitted = (await submitRes.json()) as {
    request_id?: string;
    status_url?: string;
    response_url?: string;
  };
  const requestId = String(submitted.request_id ?? "").trim();
  if (!requestId) {
    throw new HttpsError("internal", "Video provider returned no request id.");
  }

  const statusUrl =
    String(submitted.status_url ?? "").trim() ||
    `${FAL_QUEUE_BASE}/requests/${requestId}/status`;
  const resultUrl =
    String(submitted.response_url ?? "").trim() ||
    `${FAL_QUEUE_BASE}/requests/${requestId}`;

  const deadline = Date.now() + 8 * 60 * 1000;
  let delayMs = 2500;
  while (Date.now() < deadline) {
    await sleep(delayMs);
    delayMs = Math.min(delayMs + 500, 8000);
    const statusRes = await fetch(`${statusUrl}?logs=0`, {
      method: "GET",
      headers: { Authorization: `Key ${params.apiKey}` },
    });
    if (!statusRes.ok) continue;
    const statusJson = (await statusRes.json()) as { status?: string };
    const status = String(statusJson.status ?? "").toUpperCase();
    if (status === "COMPLETED") break;
    if (status === "FAILED" || status === "CANCELLED" || status === "ERROR") {
      throw new HttpsError("internal", "Video generation failed. Please try again.");
    }
  }

  const resultRes = await fetch(resultUrl, {
    method: "GET",
    headers: { Authorization: `Key ${params.apiKey}` },
  });
  if (!resultRes.ok) {
    const body = await resultRes.text().catch(() => "");
    console.error("Fal Wait2 video result error", resultRes.status, body.slice(0, 500));
    throw new HttpsError("internal", "Video generation failed. Please try again.");
  }
  const resultJson = (await resultRes.json()) as {
    video?: { url?: string };
    data?: { video?: { url?: string } };
  };
  const videoUrl =
    resultJson.video?.url?.trim() ||
    resultJson.data?.video?.url?.trim() ||
    "";
  if (!videoUrl) {
    throw new HttpsError("internal", "Video generation returned no video.");
  }
  return { videoUrl, requestId };
}

async function copyRemoteVideoToStorage(params: {
  sourceUrl: string;
  storagePath: string;
}): Promise<{ downloadUrl: string }> {
  const res = await fetch(params.sourceUrl);
  if (!res.ok) {
    throw new HttpsError("internal", "Could not download generated video.");
  }
  const contentType = res.headers.get("content-type") || "video/mp4";
  const buffer = Buffer.from(await res.arrayBuffer());
  const file = bucket().file(params.storagePath);
  await file.save(buffer, {
    metadata: {
      contentType,
      metadata: { purpose: "wait2AiVideo" },
    },
    resumable: false,
  });
  const token = randomUUID();
  await file.setMetadata({
    metadata: {
      firebaseStorageDownloadTokens: token,
      purpose: "wait2AiVideo",
    },
  });
  const encoded = encodeURIComponent(params.storagePath);
  return {
    downloadUrl:
      `https://firebasestorage.googleapis.com/v0/b/${bucket().name}/o/` +
      `${encoded}?alt=media&token=${token}`,
  };
}

async function refundTokens(params: {
  uid: string;
  amount: number;
  creationRef: FirebaseFirestore.DocumentReference;
  reason: string;
}): Promise<void> {
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(params.creationRef);
    if (!snap.exists) return;
    const data = snap.data()!;
    if (data.refunded === true) return;
    if (data.status === "succeeded" || data.status === "refunded") return;
    const userRef = db.collection("users").doc(params.uid);
    const userSnap = await tx.get(userRef);
    const coins = Number(userSnap.data()?.aiCoins ?? 0);
    tx.update(userRef, {
      aiCoins: coins + params.amount,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(params.creationRef, {
      status: "refunded" satisfies GenerationStatus,
      refunded: true,
      refundReason: params.reason,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
}

/**
 * Wait 2 — From gallery → video memory.
 * Requires ≥1 uploaded still image under the user's wait2 Storage path.
 */
export const generateWait2AiVideo = onCall(
  {
    invoker: "public",
    enforceAppCheck: false,
    secrets: [falKey],
    timeoutSeconds: 540,
    memory: "2GiB",
  },
  async (request) => {
    const uid = requireAuth(request);
    const prompt = assertMeaningfulAiPrompt(request.data?.prompt, {
      minChars: MIN_PROMPT_CHARS,
      tooShortMessage: "Write a short story before generating a video.",
    });

    const rawSources = Array.isArray(request.data?.sourceMediaUrls)
      ? (request.data.sourceMediaUrls as unknown[])
      : [];
    if (rawSources.length < 1) {
      throw new HttpsError(
        "failed-precondition",
        "Add at least one photo from your gallery before generating a video."
      );
    }
    if (rawSources.length > MAX_SOURCE_IMAGES) {
      throw new HttpsError(
        "invalid-argument",
        `You can use up to ${MAX_SOURCE_IMAGES} photos for a Wait 2 video.`
      );
    }
    const sourceMediaUrls = assertOwnedWait2Urls(
      uid,
      rawSources.map((u) => String(u ?? "").trim()).filter(Boolean)
    );

    const creationId = randomUUID();
    const creationRef = db
      .collection("users")
      .doc(uid)
      .collection("wait2Creations")
      .doc(creationId);

    await db.runTransaction(async (tx) => {
      const userRef = db.collection("users").doc(uid);
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        throw new HttpsError("not-found", "User profile missing.");
      }
      const rawCoins = userSnap.data()?.aiCoins;
      const hasAiCoinsField = rawCoins !== undefined && rawCoins !== null;
      const coins = hasAiCoinsField ? Number(rawCoins) : 100;
      if (!Number.isFinite(coins) || coins < VIDEO_GENERATION_TOKEN_COST) {
        throw new HttpsError(
          "failed-precondition",
          `Not enough AI coins for video generation. balance=${Number.isFinite(coins) ? coins : 0} cost=${VIDEO_GENERATION_TOKEN_COST}`
        );
      }
      tx.update(userRef, {
        aiCoins: coins - VIDEO_GENERATION_TOKEN_COST,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.set(creationRef, {
        creationId,
        ownerUid: uid,
        creationType: "gallery_video",
        sourceMode: "from_gallery",
        prompt,
        referenceImageUrls: [],
        sourceMediaUrls,
        outputImageUrl: null,
        outputVideoUrl: null,
        status: "pending" satisfies GenerationStatus,
        tokenCost: VIDEO_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
        refunded: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    });

    const startImageUrl = sourceMediaUrls[0];
    const elementImageUrls = sourceMediaUrls.slice(1);
    // Kling needs at least one element in some configs — duplicate start if alone.
    const elements =
      elementImageUrls.length > 0 ? elementImageUrls : [startImageUrl];

    const apiKey = falKey.value();
    const ownerVoiceId = await ensureOwnerKlingVoiceId({ uid, apiKey });
    const spokenLine = ownerVoiceId
      ? buildSpokenDialogueLine(prompt)
      : null;

    try {
      await creationRef.set(
        {
          status: "running" satisfies GenerationStatus,
          ownerVoiceBound: Boolean(ownerVoiceId),
          spokenLine: spokenLine || null,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      const fal = await callFalVideoGenerate({
        apiKey,
        prompt: buildWait2VideoPrompt(prompt, spokenLine),
        startImageUrl,
        elementImageUrls: elements,
        ownerVoiceId,
      });

      const storagePath = `users/${uid}/wait2/${creationId}/output.mp4`;
      const stored = await copyRemoteVideoToStorage({
        sourceUrl: fal.videoUrl,
        storagePath,
      });

      await creationRef.set(
        {
          status: "succeeded" satisfies GenerationStatus,
          outputVideoUrl: stored.downloadUrl,
          storagePath,
          falRequestId: fal.requestId ?? null,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          completedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      return {
        creationId,
        status: "succeeded",
        outputVideoUrl: stored.downloadUrl,
        storagePath,
        tokenCost: VIDEO_GENERATION_TOKEN_COST,
        modelId: FAL_MODEL_ID,
      };
    } catch (error) {
      console.error("generateWait2AiVideo failed", error);
      await refundTokens({
        uid,
        amount: VIDEO_GENERATION_TOKEN_COST,
        creationRef,
        reason: "generation_failed",
      });
      if (error instanceof HttpsError) throw error;
      throw new HttpsError(
        "internal",
        "Video generation failed. Tokens were refunded."
      );
    }
  }
);
