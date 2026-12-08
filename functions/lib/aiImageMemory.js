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
exports.getAiImageGenerationStatus = exports.lockAiImageMemory = exports.generateAiImageMemory = exports.IMAGE_GENERATION_TOKEN_COST = exports.falKey = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const params_1 = require("firebase-functions/params");
const crypto_1 = require("crypto");
const db = admin.firestore();
const bucket = () => admin.storage().bucket();
/** Fal.ai API key — configured via: firebase functions:secrets:set FAL_KEY */
exports.falKey = (0, params_1.defineSecret)("FAL_KEY");
/** Backend-controlled cost (never trust the client). */
exports.IMAGE_GENERATION_TOKEN_COST = 10;
/** Fal FLUX.1 Kontext [max] multi — dual headshot refs + stronger identity adherence. */
const FAL_MODEL_ID = "fal-ai/flux-pro/kontext/max/multi";
const FAL_ENDPOINT = `https://fal.run/${FAL_MODEL_ID}`;
/**
 * Moderate CFG — strong enough for identity instructions without over-editing faces.
 * Default on Fal is 3.5; slightly higher improves prompt adherence for dual-identity locks.
 */
const FAL_GUIDANCE_SCALE = 4.5;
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
 * Detailed Fumble AI Image prompt: dual identity lock + memory scene.
 * Person A/B headshots are passed separately as image_urls (Image 1 / Image 2).
 */
function buildImagePrompt(input) {
    const memory = input.memory.trim();
    const meta = input.meta.trim();
    const hint = (input.extraHint ?? "").trim();
    const personA = input.ownerName.trim() || "Person A";
    const personB = input.peerName.trim() || "Person B";
    return [
        "Create one photorealistic cinematic photograph of two real people meeting in the same scene.",
        `Use image 1 ONLY as the identity reference for ${personA}.`,
        `Use image 2 ONLY as the identity reference for ${personB}.`,
        `Both ${personA} and ${personB} must appear clearly in frame and remain equally recognizable.`,
        "CRITICAL identity lock for BOTH people: copy face shape, eyes, nose, mouth, skin tone, age, hairline, hairstyle, and facial hair EXACTLY from each reference photo.",
        "If a reference person is clean-shaven, they MUST stay clean-shaven — do not add a beard, stubble, goatee, or mustache.",
        "If a reference person has facial hair, keep that exact facial hair; do not remove or restyle it.",
        "Do not invent new faces, swap identities, blend faces, or replace either person with a celebrity lookalike or stranger.",
        "Clothing may suit the party/meeting scene, but must not change identity, face, or facial hair.",
        "Give equal identity fidelity to image 1 and image 2 — never favor one person over the other.",
        "Use the memory only for scene, setting, action, and mood — never to change who they are.",
        `Encounter memory to depict: ${memory}`,
        meta ? `Encounter context: ${meta}.` : "",
        hint
            ? `Additional creative direction from the user (must not override identity or facial hair): ${hint}`
            : "",
        "Natural lighting, authentic body language, candid documentary feel, no text overlays, no watermarks.",
        `Final check: image 1 must still look exactly like ${personA}; image 2 must still look exactly like ${personB}, including facial hair presence/absence.`,
    ]
        .filter(Boolean)
        .join(" ");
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
async function callFalGenerate(params) {
    const response = await fetch(FAL_ENDPOINT, {
        method: "POST",
        headers: {
            Authorization: `Key ${params.apiKey}`,
            "Content-Type": "application/json",
        },
        body: JSON.stringify({
            prompt: params.prompt,
            image_urls: params.imageUrls,
            // Landscape cinematic frame — matches Fumble AI Memory listing/detail UI.
            aspect_ratio: "16:9",
            num_images: 1,
            output_format: "jpeg",
            safety_tolerance: "2",
            guidance_scale: FAL_GUIDANCE_SCALE,
            // Keep off — prompt enhancement can weaken explicit identity locks.
            enhance_prompt: false,
        }),
    });
    if (!response.ok) {
        const body = await response.text().catch(() => "");
        console.error("Fal.ai error", response.status, body.slice(0, 500));
        const lower = body.toLowerCase();
        if (response.status === 401 ||
            response.status === 403 ||
            lower.includes("exhausted balance") ||
            lower.includes("user is locked")) {
            throw new https_1.HttpsError("failed-precondition", "AI image generation is temporarily unavailable. Our image provider has no credit left — please try again later.");
        }
        throw new https_1.HttpsError("internal", "Image generation failed. Please try again.");
    }
    const json = (await response.json());
    const imageUrl = json.images?.[0]?.url?.trim() ?? "";
    if (!imageUrl) {
        throw new https_1.HttpsError("internal", "Image generation returned no image.");
    }
    return { imageUrl, seed: json.seed };
}
async function copyRemoteImageToStorage(params) {
    const res = await fetch(params.sourceUrl);
    if (!res.ok) {
        throw new https_1.HttpsError("internal", "Could not download generated image.");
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
    const token = (0, crypto_1.randomUUID)();
    await file.setMetadata({
        metadata: {
            firebaseStorageDownloadTokens: token,
            purpose: "aiImageMemory",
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
async function lockSucceededGeneration(params) {
    const { uid, peerUid, generationId } = params;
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
        throw new https_1.HttpsError("not-found", "Generation not found.");
    }
    const gen = genSnap.data();
    if (gen.ownerUid !== uid || gen.peerUid !== peerUid) {
        throw new https_1.HttpsError("permission-denied", "Not your generation.");
    }
    if (gen.status !== "succeeded") {
        throw new https_1.HttpsError("failed-precondition", "Only a completed generation can be locked.");
    }
    const imageUrl = String(gen.imageUrl ?? "").trim();
    const storagePath = String(gen.storagePath ?? "").trim();
    if (!imageUrl || !storagePath) {
        throw new https_1.HttpsError("failed-precondition", "Generation has no stored image.");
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
        imageUrl,
        storagePath,
        locked: true,
    };
}
/**
 * Generate an AI Image Memory for a Fumbled connection.
 * Auth + encounter ownership + token reservation are enforced server-side.
 *
 * Also accepts `mode: "lock"` so Lock can reuse this Cloud Run service when
 * `lockAiImageMemory` is blocked by Cloud Run IAM (Firebase ID token rejected).
 */
exports.generateAiImageMemory = (0, https_1.onCall)({
    // Cloud Run IAM must be public for callable + Firebase Auth; Auth is still
    // enforced in requireAuth(). TODO(security): re-enable App Check before prod.
    invoker: "public",
    enforceAppCheck: false,
    secrets: [exports.falKey],
    timeoutSeconds: 300,
    memory: "1GiB",
}, async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const mode = String(request.data?.mode ?? "").trim().toLowerCase();
    if (mode === "lock") {
        const generationId = String(request.data?.generationId ?? "").trim();
        if (!generationId) {
            throw new https_1.HttpsError("invalid-argument", "generationId is required.");
        }
        return lockSucceededGeneration({ uid, peerUid, generationId });
    }
    const extraHint = String(request.data?.extraHint ?? "").trim().slice(0, 500);
    const connection = await assertConnectionAccess(uid, peerUid);
    const memory = String(connection.note ?? "").trim();
    if (memory.length < 8) {
        throw new https_1.HttpsError("failed-precondition", "Record a memory before generating an AI image.");
    }
    const ownerSnap = await db.collection("users").doc(uid).get();
    if (!ownerSnap.exists) {
        throw new https_1.HttpsError("not-found", "User profile missing.");
    }
    const owner = ownerSnap.data();
    const ownerPhoto = owner.photoUrl;
    const peerPhoto = connection.photoUrl;
    if (!isHttpUrl(ownerPhoto) || !isHttpUrl(peerPhoto)) {
        throw new https_1.HttpsError("failed-precondition", "Both people need cloud profile photos before AI image generation.");
    }
    const generationId = (0, crypto_1.randomUUID)();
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
            throw new https_1.HttpsError("not-found", "User profile missing.");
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
            cost: exports.IMAGE_GENERATION_TOKEN_COST,
            hasAiCoinsField,
            seededDefault: !hasAiCoinsField,
        });
        if (!Number.isFinite(coins) || coins < exports.IMAGE_GENERATION_TOKEN_COST) {
            console.warn("generateAiImageMemory insufficient coins", {
                uid,
                peerUid,
                rawAiCoins: rawCoins ?? null,
                parsedCoins: coins,
                cost: exports.IMAGE_GENERATION_TOKEN_COST,
            });
            throw new https_1.HttpsError("failed-precondition", `Not enough AI coins for image generation. balance=${Number.isFinite(coins) ? coins : 0} cost=${exports.IMAGE_GENERATION_TOKEN_COST}`);
        }
        tx.update(userRef, {
            aiCoins: coins - exports.IMAGE_GENERATION_TOKEN_COST,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.set(generationRef, {
            generationId,
            ownerUid: uid,
            peerUid,
            encounterPath: `users/${uid}/connections/${peerUid}`,
            status: "pending",
            tokenCost: exports.IMAGE_GENERATION_TOKEN_COST,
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
        await generationRef.set({
            status: "running",
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        const fal = await callFalGenerate({
            apiKey: exports.falKey.value(),
            prompt,
            imageUrls: [ownerPhoto, peerPhoto],
        });
        const storagePath = `users/${uid}/connections/${peerUid}/aiImages/${generationId}.jpg`;
        const stored = await copyRemoteImageToStorage({
            sourceUrl: fal.imageUrl,
            storagePath,
        });
        await generationRef.set({
            status: "succeeded",
            imageUrl: stored.downloadUrl,
            storagePath,
            falSeed: fal.seed ?? null,
            // Never store Fal temporary URL long-term as the sole reference.
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            completedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        return {
            generationId,
            status: "succeeded",
            imageUrl: stored.downloadUrl,
            tokenCost: exports.IMAGE_GENERATION_TOKEN_COST,
            modelId: FAL_MODEL_ID,
        };
    }
    catch (error) {
        console.error("generateAiImageMemory failed", error);
        await refundTokens({
            uid,
            amount: exports.IMAGE_GENERATION_TOKEN_COST,
            generationRef,
            reason: "generation_failed",
        });
        if (error instanceof https_1.HttpsError)
            throw error;
        throw new https_1.HttpsError("internal", "Image generation failed. Tokens were refunded.");
    }
});
/**
 * Lock a successfully generated AI image as the encounter's selected memory.
 * Writes the locked reference onto both users' connection docs (Admin SDK).
 */
exports.lockAiImageMemory = (0, https_1.onCall)({
    // Required so Firebase ID tokens are not rejected at Cloud Run IAM.
    invoker: "public",
    // TODO(security): re-enable App Check before production.
    enforceAppCheck: false,
}, async (request) => {
    const uid = requireAuth(request);
    const peerUid = String(request.data?.peerUid ?? "").trim();
    const generationId = String(request.data?.generationId ?? "").trim();
    if (!generationId) {
        throw new https_1.HttpsError("invalid-argument", "generationId is required.");
    }
    return lockSucceededGeneration({ uid, peerUid, generationId });
});
/**
 * Read generation status for the caller's own job.
 */
exports.getAiImageGenerationStatus = (0, https_1.onCall)({
    invoker: "public",
    // TODO(security): re-enable App Check before production.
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
        .collection("aiImageGenerations")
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
        imageUrl: data.imageUrl ?? null,
        locked: data.locked === true,
        tokenCost: data.tokenCost ?? exports.IMAGE_GENERATION_TOKEN_COST,
        modelId: data.modelId ?? FAL_MODEL_ID,
        errorMessage: data.errorMessage ?? null,
    };
});
//# sourceMappingURL=aiImageMemory.js.map