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
exports.getAiVideoGenerationStatus = exports.generateAiVideoMemory = exports.VIDEO_GENERATION_TOKEN_COST = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const crypto_1 = require("crypto");
const aiImageMemory_1 = require("./aiImageMemory");
const aiPromptValidation_1 = require("./aiPromptValidation");
const voiceDialogue_1 = require("./voiceDialogue");
const db = admin.firestore();
const bucket = () => admin.storage().bucket();
/** Backend-controlled cost (never trust the client). Video is more expensive. */
exports.VIDEO_GENERATION_TOKEN_COST = 20;
/**
 * Fal Kling 4.0 Reference-to-Video.
 * Profile-image elements + optional voice_ids (@Voice1) for creator speech.
 * (O3 Pro only binds voice_id on video elements — not usable with photos alone.)
 */
const FAL_MODEL_ID = "kling/v4/reference-to-video";
const FAL_QUEUE_BASE = `https://queue.fal.run/${FAL_MODEL_ID}`;
/** Portrait clip — matches Base44 Full Fumble AI Video Memory (9:16). */
const VIDEO_DURATION_SECONDS = 8;
const VIDEO_ASPECT_RATIO = "9:16";
/** Kling 4.0 allows much longer prompts; keep a practical cap. */
const FAL_VIDEO_PROMPT_MAX_CHARS = 8000;
/** User-facing copy — never surface provider jargon. */
const MSG_VIDEO_UNAVAILABLE = "We couldn't create this video right now. Please try again in a moment.";
const MSG_VIDEO_PROVIDER_CREDIT = "AI video generation is temporarily unavailable. Please try again later.";
const MSG_VIDEO_FAILED_RETRY = "Video generation failed. Please try again.";
const MSG_VIDEO_FAILED_REFUNDED = "Video generation failed. Tokens were refunded.";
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
function mapFalVideoHttpError(status, body) {
    const lower = body.toLowerCase();
    if (status === 401 ||
        status === 403 ||
        lower.includes("exhausted balance") ||
        lower.includes("user is locked")) {
        return new https_1.HttpsError("failed-precondition", MSG_VIDEO_PROVIDER_CREDIT);
    }
    // 422 / moderation / schema — keep copy general for users.
    if (status === 422 ||
        lower.includes("string_too_long") ||
        lower.includes("at most 2500") ||
        lower.includes("content") ||
        lower.includes("safety") ||
        lower.includes("moderation") ||
        lower.includes("rejected")) {
        return new https_1.HttpsError("failed-precondition", MSG_VIDEO_UNAVAILABLE);
    }
    return new https_1.HttpsError("internal", MSG_VIDEO_FAILED_RETRY);
}
function isRetryableVideoReject(error) {
    return (error instanceof https_1.HttpsError &&
        error.code === "failed-precondition" &&
        error.message === MSG_VIDEO_UNAVAILABLE);
}
function formatEncounterMeta(data) {
    const parts = [];
    const place = String(data.fumblePlace ?? "").trim();
    if (place)
        parts.push(`Location: ${place}`);
    const fumbledAt = data.fumbledAt;
    if (fumbledAt && typeof fumbledAt.toDate === "function") {
        const d = fumbledAt.toDate();
        parts.push(`Date: ${d.toLocaleDateString("en-US", {
            year: "numeric",
            month: "long",
            day: "numeric",
        })}`);
        parts.push(`Time: ${d.toLocaleTimeString("en-US", {
            hour: "2-digit",
            minute: "2-digit",
        })}`);
    }
    return parts.join(". ");
}
/**
 * Kling 4.0 Reference-to-Video prompt (practical char cap with memory).
 *
 * @Element1 / @Element2 map to Fal `elements` (owner / peer) — order unchanged.
 * start_image_url is the locked AI image (first-frame continuity).
 */
function buildVideoPrompt(input) {
    const personA = input.ownerName.trim() || "Person A";
    const personB = input.peerName.trim() || "Person B";
    const meta = input.meta.trim();
    const spoken = (input.spokenLine ?? "").trim();
    const hasDialogue = spoken.length > 0;
    const audioRule = hasDialogue
        ? `Audio: @Element1 (${personA}) speaks using @Voice1, saying exactly: "${spoken}". Keep ambient sound under the dialogue. @Element2 does not speak. Lip-sync @Element1 to the line. No robotic/unintelligible voices or SFX spam.`
        : "Audio: ambient + soft music under the scene; never invent dialogue/quotes/names. If speech is unreliable, use ambience. No robotic/unintelligible voices or SFX spam.";
    const prefix = [
        "Generate one 8s photorealistic 9:16 vertical portrait video that continues the locked AI Memory Image as the exact first frame — not a new scene.",
        "Keep the entire shot in a tall phone frame (portrait), never landscape. Compose motion for upright vertical viewing.",
        `@Element1 is exclusively ${personA}. @Element2 is exclusively ${personB}. Keep both faces consistent with their element refs and the start image for the whole clip. No identity swap, blend, morph, or drift.`,
        "Preserve start-image location, environment, background, clothing, poses, lighting, camera, and composition. Do not change location, event, or suddenly reposition anyone.",
        "Memory is the source of truth for action. Animate only what fits the memory and start frame — no forced generic handshake/hug/walk/pose. Abstract talk topics = body language only (no charts/text/props). Asides about things they skipped are background color, not the main action.",
        "8s = one continuous moment from the start frame. Finish in-progress actions; do not restart finished ones (e.g. completed handshake → conversation). Gradual motion; no hard cuts, location jumps, or scene resets.",
        "Natural motion: blink, breathe, eye contact, gestures, correct hands/anatomy; spontaneous, not choreographed. Interact with each other, not the camera, unless the memory says so. Subtle camera only; stable lighting/shadows; candid documentary feel.",
        audioRule,
        "Priority: identity → memory accuracy → natural motion → cinematic polish.",
    ].join(" ");
    const suffix = ` Final: @Element1 looks like ${personA}; @Element2 looks like ${personB}; video continues the start image in 9:16 portrait and tells the memory.`;
    const metaPart = meta ? ` Context: ${meta}.` : "";
    const fixedLen = prefix.length + metaPart.length + suffix.length;
    const memoryBudget = Math.max(80, FAL_VIDEO_PROMPT_MAX_CHARS - fixedLen - " Memory: ".length);
    let memory = input.memory.trim();
    if (memory.length > memoryBudget) {
        memory = `${memory.slice(0, Math.max(0, memoryBudget - 1))}…`;
    }
    const memoryPart = memory ? ` Memory: ${memory}` : "";
    const prompt = `${prefix}${memoryPart}${metaPart}${suffix}`;
    return prompt.length <= FAL_VIDEO_PROMPT_MAX_CHARS
        ? prompt
        : prompt.slice(0, FAL_VIDEO_PROMPT_MAX_CHARS);
}
async function assertConnectionAccess(uid, peerUid) {
    const peer = peerUid.trim();
    if (!peer || peer === uid) {
        throw new https_1.HttpsError("invalid-argument", "Invalid peerUid.");
    }
    const snap = await db
        .collection("users")
        .doc(uid)
        .collection("connections")
        .doc(peer)
        .get();
    if (!snap.exists) {
        throw new https_1.HttpsError("permission-denied", "You do not have access to this encounter.");
    }
    return snap.data();
}
async function callFalVideoGenerate(params) {
    const voiceId = (params.ownerVoiceId ?? "").trim();
    const ownerElement = {
        frontal_image_url: params.ownerPhotoUrl,
        reference_image_urls: [params.ownerPhotoUrl],
    };
    if (voiceId) {
        ownerElement.voice_id = voiceId;
    }
    const body = {
        prompt: params.prompt,
        start_image_url: params.startImageUrl,
        elements: [
            ownerElement,
            {
                frontal_image_url: params.peerPhotoUrl,
                reference_image_urls: [params.peerPhotoUrl],
            },
        ],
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
        const errBody = await submitRes.text().catch(() => "");
        console.error("Fal.ai video submit error", submitRes.status, errBody.slice(0, 800));
        throw mapFalVideoHttpError(submitRes.status, errBody);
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
    // Poll queue until COMPLETED / FAILED (video jobs are long-running).
    const deadline = Date.now() + 8 * 60 * 1000;
    let delayMs = 2500;
    while (Date.now() < deadline) {
        await sleep(delayMs);
        delayMs = Math.min(delayMs + 500, 8000);
        const statusRes = await fetch(`${statusUrl}?logs=0`, {
            method: "GET",
            headers: { Authorization: `Key ${params.apiKey}` },
        });
        if (!statusRes.ok) {
            const body = await statusRes.text().catch(() => "");
            console.error("Fal.ai video status error", statusRes.status, body.slice(0, 500));
            continue;
        }
        const statusJson = (await statusRes.json());
        const status = String(statusJson.status ?? "").toUpperCase();
        if (status === "COMPLETED")
            break;
        if (status === "FAILED" || status === "CANCELLED" || status === "ERROR") {
            console.error("Fal.ai video failed", statusJson);
            throw new https_1.HttpsError("internal", MSG_VIDEO_UNAVAILABLE);
        }
    }
    const resultRes = await fetch(resultUrl, {
        method: "GET",
        headers: { Authorization: `Key ${params.apiKey}` },
    });
    if (!resultRes.ok) {
        const body = await resultRes.text().catch(() => "");
        console.error("Fal.ai video result error", resultRes.status, body.slice(0, 500));
        throw mapFalVideoHttpError(resultRes.status, body);
    }
    const resultJson = (await resultRes.json());
    const videoUrl = resultJson.video?.url?.trim() ||
        resultJson.data?.video?.url?.trim() ||
        "";
    if (!videoUrl) {
        console.error("Fal.ai video missing url", JSON.stringify(resultJson).slice(0, 500));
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
            metadata: {
                purpose: "aiVideoMemory",
            },
        },
        resumable: false,
    });
    const token = (0, crypto_1.randomUUID)();
    await file.setMetadata({
        metadata: {
            firebaseStorageDownloadTokens: token,
            purpose: "aiVideoMemory",
        },
    });
    const encoded = encodeURIComponent(params.storagePath);
    const downloadUrl = `https://firebasestorage.googleapis.com/v0/b/${bucket().name}/o/` +
        `${encoded}?alt=media&token=${token}`;
    return { downloadUrl, contentType };
}
async function refundTokens(params) {
    await db.runTransaction(async (tx) => {
        const genSnap = await tx.get(params.generationRef);
        if (!genSnap.exists)
            return;
        const gen = genSnap.data();
        if (gen.refunded === true)
            return;
        if (gen.status === "succeeded" || gen.status === "refunded")
            return;
        const userRef = db.collection("users").doc(params.uid);
        const userSnap = await tx.get(userRef);
        const coins = Number(userSnap.data()?.aiCoins ?? 0);
        tx.update(userRef, {
            aiCoins: coins + params.amount,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.update(params.generationRef, {
            status: "refunded",
            refunded: true,
            refundReason: params.reason,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    });
}
async function lockSucceededVideoGeneration(params) {
    const { uid, peerUid, generationId } = params;
    await assertConnectionAccess(uid, peerUid);
    const generationRef = db
        .collection("users")
        .doc(uid)
        .collection("connections")
        .doc(peerUid)
        .collection("aiVideoGenerations")
        .doc(generationId);
    const genSnap = await generationRef.get();
    if (!genSnap.exists) {
        throw new https_1.HttpsError("not-found", "Generation not found.");
    }
    const gen = genSnap.data();
    if (gen.ownerUid !== uid || gen.peerUid !== peerUid) {
        throw new https_1.HttpsError("permission-denied", "Not your generation.");
    }
    if (gen.status !== "succeeded") {
        throw new https_1.HttpsError("failed-precondition", "Only a completed generation can be locked.");
    }
    const videoUrl = String(gen.videoUrl ?? "").trim();
    const storagePath = String(gen.storagePath ?? "").trim();
    if (!videoUrl || !storagePath) {
        throw new https_1.HttpsError("failed-precondition", "Generation has no stored video.");
    }
    const now = admin.firestore.FieldValue.serverTimestamp();
    const lockedFields = {
        aiVideoUrl: videoUrl,
        aiVideoStoragePath: storagePath,
        aiVideoGenerationId: generationId,
        aiVideoLockedAt: now,
        updatedAt: now,
    };
    const batch = db.batch();
    batch.set(db.collection("users").doc(uid).collection("connections").doc(peerUid), lockedFields, { merge: true });
    batch.set(db.collection("users").doc(peerUid).collection("connections").doc(uid), lockedFields, { merge: true });
    batch.set(generationRef, {
        locked: true,
        lockedAt: now,
        updatedAt: now,
    }, { merge: true });
    await batch.commit();
    return {
        ok: true,
        generationId,
        videoUrl,
        storagePath,
        locked: true,
    };
}
/**
 * Generate an AI Video Memory for a Fumbled connection.
 * Requires a locked AI Image Memory on the same encounter — never substitutes.
 */
exports.generateAiVideoMemory = (0, https_1.onCall)({
    invoker: "public",
    enforceAppCheck: false,
    secrets: [aiImageMemory_1.falKey],
    // Kling queue jobs commonly take several minutes.
    timeoutSeconds: 540,
    memory: "2GiB",
}, async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const mode = String(request.data?.mode ?? "").trim().toLowerCase();
    if (mode === "lock") {
        const generationId = String(request.data?.generationId ?? "").trim();
        if (!generationId) {
            throw new https_1.HttpsError("invalid-argument", "generationId is required.");
        }
        return lockSucceededVideoGeneration({ uid, peerUid, generationId });
    }
    const connection = await assertConnectionAccess(uid, peerUid);
    const memory = (0, aiPromptValidation_1.assertMeaningfulAiPrompt)(connection.note, {
        tooShortMessage: "Record a memory before generating an AI video.",
    });
    const lockedImageUrl = String(connection.aiImageUrl ?? "").trim();
    if (!isHttpUrl(lockedImageUrl)) {
        throw new https_1.HttpsError("failed-precondition", "Lock an AI Image Memory before generating video.");
    }
    const ownerSnap = await db.collection("users").doc(uid).get();
    if (!ownerSnap.exists) {
        throw new https_1.HttpsError("not-found", "User profile missing.");
    }
    const owner = ownerSnap.data();
    const ownerPhoto = owner.photoUrl;
    const peerPhoto = connection.photoUrl;
    if (!isHttpUrl(ownerPhoto) || !isHttpUrl(peerPhoto)) {
        throw new https_1.HttpsError("failed-precondition", "Both people need cloud profile photos before AI video generation.");
    }
    const generationId = (0, crypto_1.randomUUID)();
    const generationRef = db
        .collection("users")
        .doc(uid)
        .collection("connections")
        .doc(peerUid)
        .collection("aiVideoGenerations")
        .doc(generationId);
    await db.runTransaction(async (tx) => {
        const userRef = db.collection("users").doc(uid);
        const userSnap = await tx.get(userRef);
        if (!userSnap.exists) {
            throw new https_1.HttpsError("not-found", "User profile missing.");
        }
        const rawCoins = userSnap.data()?.aiCoins;
        const hasAiCoinsField = rawCoins !== undefined && rawCoins !== null;
        const DEFAULT_AI_COINS = 100;
        const coins = hasAiCoinsField ? Number(rawCoins) : DEFAULT_AI_COINS;
        console.info("generateAiVideoMemory token check", {
            uid,
            peerUid,
            rawAiCoins: rawCoins ?? null,
            parsedCoins: coins,
            cost: exports.VIDEO_GENERATION_TOKEN_COST,
            hasAiCoinsField,
            seededDefault: !hasAiCoinsField,
        });
        if (!Number.isFinite(coins) || coins < exports.VIDEO_GENERATION_TOKEN_COST) {
            throw new https_1.HttpsError("failed-precondition", `Not enough AI coins for video generation. balance=${Number.isFinite(coins) ? coins : 0} cost=${exports.VIDEO_GENERATION_TOKEN_COST}`);
        }
        tx.update(userRef, {
            aiCoins: coins - exports.VIDEO_GENERATION_TOKEN_COST,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.set(generationRef, {
            generationId,
            ownerUid: uid,
            peerUid,
            encounterPath: `users/${uid}/connections/${peerUid}`,
            status: "pending",
            tokenCost: exports.VIDEO_GENERATION_TOKEN_COST,
            modelId: FAL_MODEL_ID,
            memorySnapshot: memory,
            encounterMeta: formatEncounterMeta(connection),
            lockedAiImageUrl: lockedImageUrl,
            ownerPhotoUrl: ownerPhoto,
            peerPhotoUrl: peerPhoto,
            refunded: false,
            locked: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    });
    const apiKey = aiImageMemory_1.falKey.value();
    const ownerVoiceId = await (0, voiceDialogue_1.ensureOwnerKlingVoiceId)({ uid, apiKey });
    const spokenLine = ownerVoiceId
        ? (0, voiceDialogue_1.buildSpokenDialogueLine)(memory)
        : null;
    const prompt = buildVideoPrompt({
        memory,
        meta: formatEncounterMeta(connection),
        ownerName: String(owner.name ?? "Person A"),
        peerName: String(connection.name ?? "Person B"),
        spokenLine,
    });
    try {
        await generationRef.set({
            status: "running",
            ownerVoiceBound: Boolean(ownerVoiceId),
            spokenLine: spokenLine || null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        // Prefer voice when enrolled; if the provider rejects the request,
        // retry once without voice so the video can still succeed.
        let fal;
        try {
            fal = await callFalVideoGenerate({
                apiKey,
                prompt,
                startImageUrl: lockedImageUrl,
                ownerPhotoUrl: ownerPhoto,
                peerPhotoUrl: peerPhoto,
                ownerVoiceId,
            });
        }
        catch (firstError) {
            if (!ownerVoiceId || !isRetryableVideoReject(firstError)) {
                throw firstError;
            }
            console.warn("generateAiVideoMemory: provider rejected with voice; retrying silent");
            const silentPrompt = buildVideoPrompt({
                memory,
                meta: formatEncounterMeta(connection),
                ownerName: String(owner.name ?? "Person A"),
                peerName: String(connection.name ?? "Person B"),
                spokenLine: null,
            });
            fal = await callFalVideoGenerate({
                apiKey,
                prompt: silentPrompt,
                startImageUrl: lockedImageUrl,
                ownerPhotoUrl: ownerPhoto,
                peerPhotoUrl: peerPhoto,
                ownerVoiceId: null,
            });
        }
        const storagePath = `users/${uid}/connections/${peerUid}/aiVideos/${generationId}.mp4`;
        const stored = await copyRemoteVideoToStorage({
            sourceUrl: fal.videoUrl,
            storagePath,
        });
        await generationRef.set({
            status: "succeeded",
            videoUrl: stored.downloadUrl,
            storagePath,
            falRequestId: fal.requestId ?? null,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            completedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        // Auto-lock onto both connection docs (same UX as image Generate).
        const locked = await lockSucceededVideoGeneration({
            uid,
            peerUid,
            generationId,
        });
        return {
            generationId,
            status: "succeeded",
            videoUrl: locked.videoUrl,
            storagePath: locked.storagePath,
            locked: true,
            tokenCost: exports.VIDEO_GENERATION_TOKEN_COST,
            modelId: FAL_MODEL_ID,
        };
    }
    catch (error) {
        console.error("generateAiVideoMemory failed", error);
        await refundTokens({
            uid,
            amount: exports.VIDEO_GENERATION_TOKEN_COST,
            generationRef,
            reason: "generation_failed",
        });
        if (error instanceof https_1.HttpsError)
            throw error;
        throw new https_1.HttpsError("internal", MSG_VIDEO_FAILED_REFUNDED);
    }
});
exports.getAiVideoGenerationStatus = (0, https_1.onCall)({
    invoker: "public",
    enforceAppCheck: false,
}, async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const generationId = String(request.data?.generationId ?? "").trim();
    if (!generationId) {
        throw new https_1.HttpsError("invalid-argument", "generationId is required.");
    }
    await assertConnectionAccess(uid, peerUid);
    const snap = await db
        .collection("users")
        .doc(uid)
        .collection("connections")
        .doc(peerUid)
        .collection("aiVideoGenerations")
        .doc(generationId)
        .get();
    if (!snap.exists) {
        throw new https_1.HttpsError("not-found", "Generation not found.");
    }
    const data = snap.data();
    if (data.ownerUid !== uid) {
        throw new https_1.HttpsError("permission-denied", "Not your generation.");
    }
    return {
        generationId,
        status: data.status,
        videoUrl: data.videoUrl ?? null,
        locked: data.locked === true,
        tokenCost: data.tokenCost ?? exports.VIDEO_GENERATION_TOKEN_COST,
        modelId: data.modelId ?? FAL_MODEL_ID,
        errorMessage: data.errorMessage ?? null,
    };
});
//# sourceMappingURL=aiVideoMemory.js.map