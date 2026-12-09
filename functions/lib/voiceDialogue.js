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
exports.buildSpokenDialogueLine = buildSpokenDialogueLine;
exports.ensureOwnerKlingVoiceId = ensureOwnerKlingVoiceId;
exports.createKlingVoiceFromSample = createKlingVoiceFromSample;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const db = admin.firestore();
const KLING_CREATE_VOICE = "fal-ai/kling-video/create-voice";
function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}
/**
 * Build a short first-person / spoken line from a memory or Wait 2 story.
 * Kept short so it fits an 8s clip.
 */
function buildSpokenDialogueLine(raw) {
    const cleaned = raw
        .trim()
        .replace(/^["“]|["”]$/g, "")
        .replace(/\s+/g, " ");
    if (!cleaned)
        return "";
    const first = cleaned.split(/(?<=[.!?])\s+/)[0]?.trim() || cleaned;
    if (first.length <= 140)
        return first;
    return `${first.slice(0, 137)}…`;
}
/**
 * Load the caller's Kling voice id (bound to video elements) if enrolled.
 * If MiniMax clone exists but Kling voice was never created (older enrollments),
 * create it from the stored sample and persist klingVoiceId.
 */
async function ensureOwnerKlingVoiceId(params) {
    const ref = db.collection("users").doc(params.uid);
    const snap = await ref.get();
    if (!snap.exists)
        return null;
    const data = snap.data();
    const existing = String(data.klingVoiceId ?? "").trim();
    if (existing)
        return existing;
    const sampleUrl = String(data.voiceSampleUrl ?? "").trim();
    if (!sampleUrl)
        return null;
    try {
        const voiceId = await createKlingVoiceFromSample({
            apiKey: params.apiKey,
            voiceUrl: sampleUrl,
        });
        await ref.set({
            klingVoiceId: voiceId,
            klingVoiceModelId: KLING_CREATE_VOICE,
            klingVoiceUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        return voiceId;
    }
    catch (error) {
        console.warn("ensureOwnerKlingVoiceId failed; continuing without voice", error);
        return null;
    }
}
/**
 * Create a Kling voice from the user's uploaded sample so O3 Pro R2V
 * can speak as @Element1 with element.voice_id.
 */
async function createKlingVoiceFromSample(params) {
    const submitRes = await fetch(`https://queue.fal.run/${KLING_CREATE_VOICE}`, {
        method: "POST",
        headers: {
            Authorization: `Key ${params.apiKey}`,
            "Content-Type": "application/json",
        },
        body: JSON.stringify({
            voice_url: params.voiceUrl,
            enable_safety_checker: true,
        }),
    });
    if (!submitRes.ok) {
        const body = await submitRes.text().catch(() => "");
        console.error("Kling create-voice submit error", submitRes.status, body.slice(0, 600));
        throw new https_1.HttpsError("internal", "Could not create a video voice from your sample. Try recording again.");
    }
    const submitted = (await submitRes.json());
    // Some sync responses may already include voice_id.
    const immediate = String(submitted.voice_id ?? "").trim();
    if (immediate)
        return immediate;
    const requestId = String(submitted.request_id ?? "").trim();
    if (!requestId) {
        throw new https_1.HttpsError("internal", "Voice provider returned no request id.");
    }
    const statusUrl = String(submitted.status_url ?? "").trim() ||
        `https://queue.fal.run/${KLING_CREATE_VOICE}/requests/${requestId}/status`;
    const resultUrl = String(submitted.response_url ?? "").trim() ||
        `https://queue.fal.run/${KLING_CREATE_VOICE}/requests/${requestId}`;
    const deadline = Date.now() + 2 * 60 * 1000;
    let delayMs = 1500;
    while (Date.now() < deadline) {
        await sleep(delayMs);
        delayMs = Math.min(delayMs + 400, 5000);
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
            throw new https_1.HttpsError("internal", "Could not create a video voice from your sample. Try recording again.");
        }
    }
    const resultRes = await fetch(resultUrl, {
        method: "GET",
        headers: { Authorization: `Key ${params.apiKey}` },
    });
    if (!resultRes.ok) {
        throw new https_1.HttpsError("internal", "Could not create a video voice from your sample. Try recording again.");
    }
    const resultJson = (await resultRes.json());
    const voiceId = String(resultJson.voice_id ?? "").trim() ||
        String(resultJson.data?.voice_id ?? "").trim();
    if (!voiceId) {
        throw new https_1.HttpsError("internal", "Voice provider returned no voice id.");
    }
    return voiceId;
}
//# sourceMappingURL=voiceDialogue.js.map