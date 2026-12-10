"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.generateWait2AiVideo = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const crypto_1 = require("crypto");
const aiImageMemory_1 = require("./aiImageMemory");
const aiVideoMemory_1 = require("./aiVideoMemory");
const aiPromptValidation_1 = require("./aiPromptValidation");
const voiceDialogue_1 = require("./voiceDialogue");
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
function requireAuth(request) {
    if (!request.auth?.uid) {
        throw new https_1.HttpsError("unauthenticated", "Authentication required.");
    }
    return request.auth.uid;
}
function isHttpUrl(value) {
    if (typeof value !== "string")
        return false;
    const v = value.trim();
    return v.startsWith("https://") || v.startsWith("http://");
}
function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}
function assertOwnedWait2Urls(uid, urls) {
    const cleaned = [];
    const enc = encodeURIComponent(`users/${uid}/wait2/`);
    const plain = `users/${uid}/wait2/`;
    for (const raw of urls) {
        if (!isHttpUrl(raw)) {
            throw new https_1.HttpsError("invalid-argument", "Invalid media URL.");
        }
        const url = raw.trim();
        if (!url.includes(enc) && !url.includes(plain)) {
            throw new https_1.HttpsError("permission-denied", "Media must belong to your Wait 2 gallery uploads.");
        }
        cleaned.push(url);
    }
    return cleaned;
}
function buildWait2VideoPrompt(prompt, spokenLine) {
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
    const clipped = story.length > budget ? `${story.slice(0, budget - 1)}…` : story;
    const out = `${prefix} Story: ${clipped}${suffix}`;
    return out.length <= FAL_VIDEO_PROMPT_MAX_CHARS
        ? out
        : out.slice(0, FAL_VIDEO_PROMPT_MAX_CHARS);
}
async function callFalVideoGenerate(params) {
    const voiceId = (params.ownerVoiceId ?? "").trim();
    const elements = params.elementImageUrls.map((url, index) => {
        const el = {
            frontal_image_url: url,
            reference_image_urls: [url],
        };
        if (index === 0 && voiceId) {
            el.voice_id = voiceId;
        }
        return el;
    });
    const body = {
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
        if (submitRes.status === 401 ||
            submitRes.status === 403 ||
            lower.includes("exhausted balance") ||
            lower.includes("user is locked")) {
            throw new https_1.HttpsError("failed-precondition", "AI video generation is temporarily unavailable. Our video provider has no credit left — please try again later.");
        }
        throw new https_1.HttpsError("internal", "Video generation failed. Please try again.");
    }
    const submitted = (await submitRes.json());
    const requestId = String(submitted.request_id ?? "").trim();
    if (!requestId) {
        throw new https_1.HttpsError("internal", "Video provider returned no request id.");
    }
    const statusUrl = String(submitted.status_url ?? "").trim() ||
        `${FAL_QUEUE_BASE}/requests/${requestId}/status`;
    const resultUrl = String(submitted.response_url ?? "").trim() ||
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
        if (!statusRes.ok)
            continue;
        const statusJson = (await statusRes.json());
        const status = String(statusJson.status ?? "").toUpperCase();
        if (status === "COMPLETED")
            break;
        if (status === "FAILED" || status === "CANCELLED" || status === "ERROR") {
            throw new https_1.HttpsError("internal", "Video generation failed. Please try again.");
        }
    }
    const resultRes = await fetch(resultUrl, {
        method: "GET",
        headers: { Authorization: `Key ${params.apiKey}` },
    });
    if (!resultRes.ok) {
        const body = await resultRes.text().catch(() => "");
        console.error("Fal Wait2 video result error", resultRes.status, body.slice(0, 500));
        throw new https_1.HttpsError("internal", "Video generation failed. Please try again.");
    }
    const resultJson = (await resultRes.json());
    const videoUrl = resultJson.video?.url?.trim() ||
        resultJson.data?.video?.url?.trim() ||
        "";
    if (!videoUrl) {
        throw new https_1.HttpsError("internal", "Video generation returned no video.");
    }
    return { videoUrl, requestId };
}
async function copyRemoteVideoToStorage(params) {
    const res = await fetch(params.sourceUrl);
    if (!res.ok) {
        throw new https_1.HttpsError("internal", "Could not download generated video.");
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
    const token = (0, crypto_1.randomUUID)();
    await file.setMetadata({
        metadata: {
            firebaseStorageDownloadTokens: token,
            purpose: "wait2AiVideo",
        },
    });
    const encoded = encodeURIComponent(params.storagePath);
    return {
        downloadUrl: `https://firebasestorage.googleapis.com/v0/b/${bucket().name}/o/` +
            `${encoded}?alt=media&token=${token}`,
    };
}
async function refundTokens(params) {
    await db.runTransaction(async (tx) => {
        const snap = await tx.get(params.creationRef);
        if (!snap.exists)
            return;
        const data = snap.data();
        if (data.refunded === true)
            return;
        if (data.status === "succeeded" || data.status === "refunded")
            return;
        const userRef = db.collection("users").doc(params.uid);
        const userSnap = await tx.get(userRef);
        const coins = Number(userSnap.data()?.aiCoins ?? 0);
        tx.update(userRef, {
            aiCoins: coins + params.amount,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.update(params.creationRef, {
            status: "refunded",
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
exports.generateWait2AiVideo = (0, https_1.onCall)({
    invoker: "public",
    enforceAppCheck: false,
    secrets: [aiImageMemory_1.falKey],
    timeoutSeconds: 540,
    memory: "2GiB",
}, async (request) => {
    const uid = requireAuth(request);
    const prompt = (0, aiPromptValidation_1.assertMeaningfulAiPrompt)(request.data?.prompt, {
        minChars: MIN_PROMPT_CHARS,
        tooShortMessage: "Write a short story before generating a video.",
    });
    const rawSources = Array.isArray(request.data?.sourceMediaUrls)
        ? request.data.sourceMediaUrls
        : [];
    if (rawSources.length < 1) {
        throw new https_1.HttpsError("failed-precondition", "Add at least one photo from your gallery before generating a video.");
    }
    if (rawSources.length > MAX_SOURCE_IMAGES) {
        throw new https_1.HttpsError("invalid-argument", `You can use up to ${MAX_SOURCE_IMAGES} photos for a Wait 2 video.`);
    }
    const sourceMediaUrls = assertOwnedWait2Urls(uid, rawSources.map((u) => String(u ?? "").trim()).filter(Boolean));
    const creationId = (0, crypto_1.randomUUID)();
    const creationRef = db
        .collection("users")
        .doc(uid)
        .collection("wait2Creations")
        .doc(creationId);
    await db.runTransaction(async (tx) => {
        const userRef = db.collection("users").doc(uid);
        const userSnap = await tx.get(userRef);
        if (!userSnap.exists) {
            throw new https_1.HttpsError("not-found", "User profile missing.");
        }
        const rawCoins = userSnap.data()?.aiCoins;
        const hasAiCoinsField = rawCoins !== undefined && rawCoins !== null;
        const coins = hasAiCoinsField ? Number(rawCoins) : 100;
        if (!Number.isFinite(coins) || coins < aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST) {
            throw new https_1.HttpsError("failed-precondition", `Not enough AI coins for video generation. balance=${Number.isFinite(coins) ? coins : 0} cost=${aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST}`);
        }
        tx.update(userRef, {
            aiCoins: coins - aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST,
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
            status: "pending",
            tokenCost: aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST,
            modelId: FAL_MODEL_ID,
            refunded: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    });
    const startImageUrl = sourceMediaUrls[0];
    const elementImageUrls = sourceMediaUrls.slice(1);
    // Kling needs at least one element in some configs — duplicate start if alone.
    const elements = elementImageUrls.length > 0 ? elementImageUrls : [startImageUrl];
    const apiKey = aiImageMemory_1.falKey.value();
    const ownerVoiceId = await (0, voiceDialogue_1.ensureOwnerKlingVoiceId)({ uid, apiKey });
    const spokenLine = ownerVoiceId
        ? (0, voiceDialogue_1.buildSpokenDialogueLine)(prompt)
        : null;
    try {
        await creationRef.set({
            status: "running",
            ownerVoiceBound: Boolean(ownerVoiceId),
            spokenLine: spokenLine || null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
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
        await creationRef.set({
            status: "succeeded",
            outputVideoUrl: stored.downloadUrl,
            storagePath,
            falRequestId: fal.requestId ?? null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            completedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        return {
            creationId,
            status: "succeeded",
            outputVideoUrl: stored.downloadUrl,
            storagePath,
            tokenCost: aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST,
            modelId: FAL_MODEL_ID,
        };
    }
    catch (error) {
        console.error("generateWait2AiVideo failed", error);
        await refundTokens({
            uid,
            amount: aiVideoMemory_1.VIDEO_GENERATION_TOKEN_COST,
            creationRef,
            reason: "generation_failed",
        });
        if (error instanceof https_1.HttpsError)
            throw error;
        throw new https_1.HttpsError("internal", "Video generation failed. Tokens were refunded.");
    }
});
//# sourceMappingURL=aiWait2Video.js.map