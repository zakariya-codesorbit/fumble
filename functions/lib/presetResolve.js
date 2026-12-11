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
exports.resolveStorageHttpUrl = resolveStorageHttpUrl;
exports.resolveWait2Preset = resolveWait2Preset;
exports.resolvePlaygroundPreset = resolvePlaygroundPreset;
exports.uploadRemoteToPresetStorage = uploadRemoteToPresetStorage;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const crypto_1 = require("crypto");
const db = admin.firestore();
const bucket = () => admin.storage().bucket();
function isHttpUrl(value) {
    if (typeof value !== "string")
        return false;
    const v = value.trim();
    return v.startsWith("https://") || v.startsWith("http://");
}
function tokenDownloadUrl(storagePath, token) {
    return (`https://firebasestorage.googleapis.com/v0/b/${bucket().name}/o/` +
        `${encodeURIComponent(storagePath)}?alt=media&token=${token}`);
}
/**
 * Storage path is canonical. Presets added through the Firebase Console may
 * only carry a path, so build a download-token URL from it (same URL shape the
 * rest of the project uses). Falls back to a stored URL when there is no path.
 * Only catalog folders are accepted, so a preset doc cannot point at user files.
 */
async function resolveStorageHttpUrl(params) {
    const path = String(params.storagePath ?? "").trim();
    if (path) {
        if (!path.startsWith(params.allowedPrefix) || path.includes("..")) {
            return null;
        }
        const file = bucket().file(path);
        const [exists] = await file.exists();
        if (!exists)
            return null;
        const [metadata] = await file.getMetadata();
        const existing = String(metadata.metadata?.firebaseStorageDownloadTokens ?? "")
            .split(",")[0]
            .trim();
        if (existing)
            return tokenDownloadUrl(path, existing);
        const token = (0, crypto_1.randomUUID)();
        await file.setMetadata({
            metadata: { firebaseStorageDownloadTokens: token },
        });
        return tokenDownloadUrl(path, token);
    }
    const direct = String(params.downloadUrl ?? "").trim();
    return isHttpUrl(direct) ? direct : null;
}
/**
 * Preset ids are Firestore document ids chosen in the Console, so the case is
 * preserved. The pattern keeps client input from addressing other documents
 * (no "/") and matches the 64-char limit used by the share rules.
 */
const PRESET_ID_PATTERN = /^[A-Za-z0-9_-]{1,64}$/;
function assertPresetId(raw, field) {
    const id = String(raw ?? "").trim();
    if (!id) {
        throw new https_1.HttpsError("invalid-argument", `${field} is required.`);
    }
    if (!PRESET_ID_PATTERN.test(id)) {
        throw new https_1.HttpsError("invalid-argument", `${field} is not valid.`);
    }
    return id;
}
async function resolveWait2Preset(presetIdRaw) {
    const presetId = assertPresetId(presetIdRaw, "presetId");
    const snap = await db.collection("wait2_presets").doc(presetId).get();
    if (!snap.exists) {
        throw new https_1.HttpsError("not-found", "Unknown Wait 2 preset.");
    }
    const data = snap.data();
    if (data.isActive !== true) {
        throw new https_1.HttpsError("failed-precondition", "This Wait 2 preset is no longer available.");
    }
    const mediaType = String(data.mediaType ?? "image").trim().toLowerCase() === "video"
        ? "video"
        : "image";
    const imageUrl = await resolveStorageHttpUrl({
        downloadUrl: data.imageUrl,
        storagePath: data.imageStoragePath,
        allowedPrefix: "wait2_presets/",
    });
    let videoUrl = null;
    if (mediaType === "video") {
        // A video preset is edited from its source clip; a poster image is optional.
        videoUrl = await resolveStorageHttpUrl({
            downloadUrl: data.videoUrl,
            storagePath: data.videoStoragePath,
            allowedPrefix: "wait2_presets/",
        });
        if (!videoUrl) {
            throw new https_1.HttpsError("failed-precondition", "This preset has no source video to edit.");
        }
    }
    else if (!imageUrl) {
        throw new https_1.HttpsError("failed-precondition", "This preset has no source image to personalize.");
    }
    const title = String(data.title ?? "").trim();
    const place = String(data.place ?? "").trim();
    const note = String(data.note ?? "").trim();
    if (!title || (!place && !note)) {
        throw new https_1.HttpsError("failed-precondition", "Preset scene details are incomplete.");
    }
    return {
        id: presetId,
        title,
        subtitle: String(data.subtitle ?? "").trim(),
        category: String(data.category ?? "").trim(),
        place,
        note,
        mediaType,
        imageUrl,
        videoUrl,
        imageStoragePath: String(data.imageStoragePath ?? "").trim() || null,
        videoStoragePath: String(data.videoStoragePath ?? "").trim() || null,
    };
}
async function resolvePlaygroundPreset(adventureIdRaw) {
    const adventureId = assertPresetId(adventureIdRaw, "adventureId");
    const snap = await db.collection("playground_presets").doc(adventureId).get();
    if (!snap.exists) {
        throw new https_1.HttpsError("not-found", "Unknown Playground adventure.");
    }
    const data = snap.data();
    if (data.isActive !== true) {
        throw new https_1.HttpsError("failed-precondition", "This Playground adventure is no longer available.");
    }
    const imageUrl = await resolveStorageHttpUrl({
        downloadUrl: data.imageUrl,
        storagePath: data.imageStoragePath,
        allowedPrefix: "playground_presets/",
    });
    if (!imageUrl) {
        throw new https_1.HttpsError("failed-precondition", "This adventure has no source image to personalize.");
    }
    const title = String(data.title ?? "").trim();
    const place = String(data.place ?? "").trim();
    const note = String(data.note ?? data.description ?? "").trim();
    if (!title || (!place && !note)) {
        throw new https_1.HttpsError("failed-precondition", "Adventure scene details are incomplete.");
    }
    return {
        id: adventureId,
        title,
        description: String(data.description ?? "").trim(),
        place,
        note,
        mediaType: "image",
        imageUrl,
        imageStoragePath: String(data.imageStoragePath ?? "").trim() || null,
    };
}
const EXTENSION_BY_CONTENT_TYPE = {
    "image/png": "png",
    "image/jpeg": "jpg",
    "image/jpg": "jpg",
    "image/webp": "webp",
    "video/mp4": "mp4",
};
/**
 * Upload remote bytes to Storage and return a tokenized download URL.
 * The file extension follows the real content type (the source presets are
 * PNGs), so `storagePathBase` is passed without an extension.
 */
async function uploadRemoteToPresetStorage(params) {
    const res = await fetch(params.sourceUrl);
    if (!res.ok) {
        throw new Error(`Failed to download preset asset (${res.status}): ${params.sourceUrl}`);
    }
    const contentType = String(res.headers.get("content-type") ?? "")
        .split(";")[0]
        .trim()
        .toLowerCase();
    const extension = EXTENSION_BY_CONTENT_TYPE[contentType];
    if (!extension || !contentType.startsWith(`${params.expectedKind}/`)) {
        throw new Error(`Unexpected content type "${contentType}" for ${params.expectedKind} asset: ${params.sourceUrl}`);
    }
    const buffer = Buffer.from(await res.arrayBuffer());
    if (buffer.length === 0) {
        throw new Error(`Preset asset is empty: ${params.sourceUrl}`);
    }
    const storagePath = `${params.storagePathBase}.${extension}`;
    const token = (0, crypto_1.randomUUID)();
    await bucket()
        .file(storagePath)
        .save(buffer, {
        metadata: {
            contentType,
            metadata: {
                firebaseStorageDownloadTokens: token,
                purpose: params.purpose,
            },
        },
        resumable: false,
    });
    return {
        downloadUrl: tokenDownloadUrl(storagePath, token),
        storagePath,
        contentType,
        bytes: buffer.length,
    };
}
//# sourceMappingURL=presetResolve.js.map