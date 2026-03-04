"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.runPhotoCleanup = exports.cleanupOrphanedPhotos = exports.moderationAudit = exports.moderateSpot = exports.listPendingSpots = exports.reportSpot = exports.submitSpot = exports.lookupSpots = exports.approvedSpots = exports.health = void 0;
const app_1 = require("firebase-admin/app");
const app_check_1 = require("firebase-admin/app-check");
const firestore_1 = require("firebase-admin/firestore");
const storage_1 = require("firebase-admin/storage");
const firebase_functions_1 = require("firebase-functions");
const https_1 = require("firebase-functions/v2/https");
const scheduler_1 = require("firebase-functions/v2/scheduler");
const node_fs_1 = require("node:fs");
const node_path_1 = require("node:path");
(0, app_1.initializeApp)();
const db = (0, firestore_1.getFirestore)();
const storage = (0, storage_1.getStorage)();
const allowedAreas = new Set(["central", "north", "downtown"]);
const allowedVibes = new Set(["low_key", "moderate", "crowded"]);
const allowedReportReasons = new Set([
    "spam",
    "duplicate",
    "inappropriate",
    "wrong_location",
    "other"
]);
const allowedModerationDecisions = new Set(["approve", "reject", "remove"]);
const PROFANITY_TERMS = [
    "shit",
    "damn",
    "fuck",
    "bitch",
    "asshole"
];
const CAMPUS_BOUNDS = {
    minLat: 42.24,
    maxLat: 42.31,
    minLng: -83.77,
    maxLng: -83.70
};
const DUPLICATE_DISTANCE_THRESHOLD_METERS = 25;
const DUPLICATE_TITLE_SIMILARITY_THRESHOLD = 0.62;
const SUBMIT_RATE_LIMIT_PER_HOUR = 16;
const REPORT_RATE_LIMIT_PER_HOUR = 24;
const PHOTO_UPLOAD_DAILY_LIMIT = 8;
const RATE_LIMIT_COLLECTION = "rateLimits";
const IDEMPOTENCY_COLLECTION = "idempotencyKeys";
const MODERATION_AUDIT_COLLECTION = "moderationAudit";
const IDEMPOTENCY_TTL_HOURS = 12;
const ORPHAN_PHOTO_GRACE_PERIOD_MS = 24 * 60 * 60 * 1000;
const ADMIN_ALLOWLIST_PATH = (0, node_path_1.resolve)(__dirname, "../../infra/firebase/admin_allowlist.txt");
let cachedAllowlist = null;
function isRecord(value) {
    return typeof value === "object" && value !== null;
}
function asString(value) {
    return typeof value === "string" ? value.trim() : "";
}
function asErrorMessage(error) {
    if (error instanceof Error) {
        return error.message;
    }
    return String(error);
}
function queryParamToString(value) {
    if (typeof value === "string") {
        return value.trim();
    }
    if (Array.isArray(value) && typeof value[0] === "string") {
        return value[0].trim();
    }
    return null;
}
function toSpotStatus(value) {
    if (value === "pending" ||
        value === "approved" ||
        value === "rejected" ||
        value === "removed") {
        return value;
    }
    return "pending";
}
function serializeTimestamp(value) {
    if (value instanceof firestore_1.Timestamp) {
        return value.toDate().toISOString();
    }
    if (value instanceof Date) {
        return value.toISOString();
    }
    return null;
}
function moderationFlagsFromData(value) {
    if (!isRecord(value)) {
        return {
            profanityFlagged: false,
            potentialDuplicate: false,
            outOfBounds: false,
            imageFlagged: false
        };
    }
    return {
        profanityFlagged: value.profanityFlagged === true,
        potentialDuplicate: value.potentialDuplicate === true,
        outOfBounds: value.outOfBounds === true,
        imageFlagged: value.imageFlagged === true
    };
}
function mapSpotSnapshot(snapshot) {
    const data = snapshot.data() ?? {};
    const moderationFlags = moderationFlagsFromData(data.moderationFlags);
    return {
        id: snapshot.id,
        title: asString(data.title),
        area: asString(data.area),
        tags: Array.isArray(data.tags)
            ? data.tags.filter((tag) => typeof tag === "string")
            : [],
        vibe: asString(data.vibe),
        lat: typeof data.lat === "number" ? data.lat : 0,
        lng: typeof data.lng === "number" ? data.lng : 0,
        status: toSpotStatus(data.status),
        notes: typeof data.notes === "string" ? data.notes : null,
        photoUrl: typeof data.photoUrl === "string" ? data.photoUrl : null,
        reportCount: typeof data.reportCount === "number" ? data.reportCount : 0,
        moderationFlags,
        createdAt: serializeTimestamp(data.createdAt),
        reviewedAt: serializeTimestamp(data.reviewedAt),
        reviewedBy: typeof data.reviewedBy === "string" ? data.reviewedBy : null,
        decisionReason: typeof data.decisionReason === "string" ? data.decisionReason : null
    };
}
function mapAuditSnapshot(snapshot) {
    const data = snapshot.data();
    return {
        id: snapshot.id,
        spotId: asString(data.spotId),
        actorEmail: asString(data.actorEmail),
        decision: asString(data.decision),
        previousStatus: toSpotStatus(data.previousStatus),
        nextStatus: toSpotStatus(data.nextStatus),
        decisionReason: typeof data.decisionReason === "string" ? data.decisionReason : null,
        createdAt: serializeTimestamp(data.createdAt)
    };
}
function loadAdminAllowlist() {
    if (cachedAllowlist !== null) {
        return cachedAllowlist;
    }
    try {
        const fileContents = (0, node_fs_1.readFileSync)(ADMIN_ALLOWLIST_PATH, "utf8");
        cachedAllowlist = new Set(fileContents
            .split(/\r?\n/u)
            .map((line) => line.trim().toLowerCase())
            .filter((line) => line.length > 0 && !line.startsWith("#")));
    }
    catch (error) {
        firebase_functions_1.logger.error("Unable to read admin allowlist", {
            path: ADMIN_ALLOWLIST_PATH,
            error: asErrorMessage(error)
        });
        cachedAllowlist = new Set();
    }
    return cachedAllowlist;
}
function isAllowlistedAdmin(email) {
    return loadAdminAllowlist().has(email.trim().toLowerCase());
}
function normalizeText(value) {
    return value
        .toLowerCase()
        .replace(/[^a-z0-9\s]/g, " ")
        .replace(/\s+/g, " ")
        .trim();
}
function escapeRegExp(value) {
    return value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
function sanitizeProfanity(value) {
    let cleaned = value;
    let flagged = false;
    for (const term of PROFANITY_TERMS) {
        const regex = new RegExp(`\\b${escapeRegExp(term)}\\b`, "giu");
        if (regex.test(cleaned)) {
            flagged = true;
            cleaned = cleaned.replace(regex, "***");
        }
    }
    return {
        cleaned: cleaned.replace(/\s+/g, " ").trim(),
        flagged
    };
}
function tokenizeTitle(title) {
    const normalized = normalizeText(title);
    if (normalized.length === 0) {
        return new Set();
    }
    return new Set(normalized.split(" ").filter((token) => token.length > 1));
}
function titleSimilarityScore(left, right) {
    const leftTokens = tokenizeTitle(left);
    const rightTokens = tokenizeTitle(right);
    if (leftTokens.size === 0 || rightTokens.size === 0) {
        return 0;
    }
    let intersection = 0;
    for (const token of leftTokens) {
        if (rightTokens.has(token)) {
            intersection += 1;
        }
    }
    const union = new Set([...leftTokens, ...rightTokens]).size;
    return union > 0 ? intersection / union : 0;
}
function haversineDistanceMeters(latA, lngA, latB, lngB) {
    const earthRadiusMeters = 6371000;
    const toRadians = (value) => (value * Math.PI) / 180;
    const deltaLat = toRadians(latB - latA);
    const deltaLng = toRadians(lngB - lngA);
    const a = Math.sin(deltaLat / 2) * Math.sin(deltaLat / 2) +
        Math.cos(toRadians(latA)) *
            Math.cos(toRadians(latB)) *
            Math.sin(deltaLng / 2) *
            Math.sin(deltaLng / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return earthRadiusMeters * c;
}
function isOutOfCampusBounds(lat, lng) {
    return (lat < CAMPUS_BOUNDS.minLat ||
        lat > CAMPUS_BOUNDS.maxLat ||
        lng < CAMPUS_BOUNDS.minLng ||
        lng > CAMPUS_BOUNDS.maxLng);
}
function evaluateImageModerationFlag(payload) {
    const hasPhoto = Boolean(payload.photoBase64 || payload.photoUrl);
    if (!hasPhoto) {
        return false;
    }
    if (payload.photoBase64) {
        const binary = Buffer.from(payload.photoBase64, "base64");
        const looksLikeJpeg = binary.length > 3 && binary[0] === 0xff && binary[1] === 0xd8;
        if (!looksLikeJpeg) {
            return true;
        }
    }
    return true;
}
function normalizeIdempotencyKey(rawValue) {
    return rawValue
        .trim()
        .toLowerCase()
        .replace(/[^a-z0-9:_-]/g, "")
        .slice(0, 120);
}
function makeIdempotencyDocId(action, clientIdentity, idempotencyKey) {
    const raw = `${action}:${clientIdentity}:${idempotencyKey}`;
    return raw.replace(/[^A-Za-z0-9:_-]/g, "_").slice(0, 240);
}
function fallbackReportIdempotencyKey(payload) {
    const details = normalizeText(payload.details ?? "").slice(0, 40);
    return `${payload.spotId}-${payload.reason}-${details}`;
}
function clientIdentityFromRequest(req) {
    const appCheckHeader = queryParamToString(req.headers["x-firebase-appcheck"]);
    if (appCheckHeader && appCheckHeader.length > 10) {
        return `appcheck:${appCheckHeader.slice(0, 24)}`;
    }
    const forwardedFor = queryParamToString(req.headers["x-forwarded-for"]);
    const ipAddress = forwardedFor
        ? forwardedFor.split(",")[0].trim()
        : typeof req.ip === "string"
            ? req.ip
            : "unknown";
    return `ip:${ipAddress}`;
}
async function verifyAppCheckTokenIfRequired(headers) {
    if (process.env.FUNCTIONS_EMULATOR === "true") {
        return;
    }
    const appCheckToken = queryParamToString(headers["x-firebase-appcheck"]);
    if (!appCheckToken) {
        throw new Error("missing-app-check-token");
    }
    await (0, app_check_1.getAppCheck)().verifyToken(appCheckToken);
}
async function enforceAppCheckOrRespond(req, res) {
    try {
        await verifyAppCheckTokenIfRequired(req.headers);
        return true;
    }
    catch (error) {
        const message = asErrorMessage(error);
        if (message === "missing-app-check-token") {
            res.status(401).json({ error: "Missing App Check token" });
            return false;
        }
        firebase_functions_1.logger.warn("App Check validation failed", { error: message });
        res.status(401).json({ error: "Invalid App Check token" });
        return false;
    }
}
async function enforceRateLimit(params) {
    const nowMs = Date.now();
    const windowStartMs = nowMs - (nowMs % params.windowMs);
    const windowEndMs = windowStartMs + params.windowMs;
    const docId = `${params.action}:${params.clientIdentity}:${windowStartMs}`
        .replace(/[^A-Za-z0-9:_-]/g, "_")
        .slice(0, 240);
    const ref = db.collection(RATE_LIMIT_COLLECTION).doc(docId);
    await db.runTransaction(async (tx) => {
        const snapshot = await tx.get(ref);
        const data = snapshot.data();
        const currentCount = typeof data?.count === "number" ? data.count : 0;
        if (currentCount >= params.limit) {
            throw new Error(`rate-limit:${params.action}`);
        }
        tx.set(ref, {
            action: params.action,
            clientIdentity: params.clientIdentity,
            count: currentCount + 1,
            windowMs: params.windowMs,
            windowStart: firestore_1.Timestamp.fromMillis(windowStartMs),
            expiresAt: firestore_1.Timestamp.fromMillis(windowEndMs),
            updatedAt: firestore_1.FieldValue.serverTimestamp()
        }, { merge: true });
    });
}
async function claimIdempotency(action, clientIdentity, key) {
    const normalizedKey = normalizeIdempotencyKey(key);
    if (normalizedKey.length < 8) {
        throw new Error("invalid-idempotency-key");
    }
    const docId = makeIdempotencyDocId(action, clientIdentity, normalizedKey);
    const ref = db.collection(IDEMPOTENCY_COLLECTION).doc(docId);
    const expiresAt = firestore_1.Timestamp.fromMillis(Date.now() + IDEMPOTENCY_TTL_HOURS * 60 * 60 * 1000);
    try {
        await ref.create({
            action,
            clientIdentity,
            idempotencyKey: normalizedKey,
            status: "processing",
            createdAt: firestore_1.FieldValue.serverTimestamp(),
            expiresAt
        });
        return { kind: "claimed", ref };
    }
    catch {
        const snapshot = await ref.get();
        if (!snapshot.exists) {
            throw new Error("idempotency-claim-failed");
        }
        const data = snapshot.data();
        if (isRecord(data?.response)) {
            return { kind: "existing", response: data.response };
        }
        throw new Error("idempotency-in-progress");
    }
}
async function finalizeIdempotency(ref, response) {
    await ref.set({
        status: "complete",
        response,
        completedAt: firestore_1.FieldValue.serverTimestamp()
    }, { merge: true });
}
async function abandonIdempotency(ref) {
    try {
        await ref.delete();
    }
    catch (error) {
        firebase_functions_1.logger.warn("Unable to clear idempotency claim", {
            docPath: ref.path,
            error: asErrorMessage(error)
        });
    }
}
function validateIdempotencyKey(value) {
    if (typeof value !== "string") {
        return undefined;
    }
    const trimmed = value.trim();
    if (trimmed.length === 0 || trimmed.length > 120) {
        return undefined;
    }
    return trimmed;
}
function validateSubmitSpotPayload(payload) {
    if (!isRecord(payload)) {
        return null;
    }
    const title = asString(payload.title);
    const lat = typeof payload.lat === "number" ? payload.lat : Number.NaN;
    const lng = typeof payload.lng === "number" ? payload.lng : Number.NaN;
    const area = asString(payload.area);
    const vibe = asString(payload.vibe);
    const notes = typeof payload.notes === "string" ? payload.notes.trim() : undefined;
    const photoUrl = typeof payload.photoUrl === "string" ? payload.photoUrl.trim() : undefined;
    const photoBase64 = typeof payload.photoBase64 === "string"
        ? payload.photoBase64.trim()
        : undefined;
    const idempotencyKey = validateIdempotencyKey(payload.idempotencyKey);
    if (title.length < 2 || title.length > 60) {
        return null;
    }
    if (!Number.isFinite(lat) || lat < -90 || lat > 90) {
        return null;
    }
    if (!Number.isFinite(lng) || lng < -180 || lng > 180) {
        return null;
    }
    if (!allowedAreas.has(area)) {
        return null;
    }
    if (!allowedVibes.has(vibe)) {
        return null;
    }
    if (notes !== undefined && notes.length > 240) {
        return null;
    }
    if (photoUrl !== undefined && photoUrl.length === 0) {
        return null;
    }
    if (photoBase64 !== undefined && photoBase64.length === 0) {
        return null;
    }
    if (photoBase64 !== undefined && photoBase64.length > 1_500_000) {
        return null;
    }
    const rawTags = payload.tags;
    if (!Array.isArray(rawTags) || rawTags.length > 8) {
        return null;
    }
    const tags = rawTags
        .map((tag) => (typeof tag === "string" ? tag.trim() : ""))
        .filter((tag) => tag.length > 0);
    if (tags.length > 8) {
        return null;
    }
    return {
        title,
        lat,
        lng,
        area,
        tags,
        vibe,
        ...(notes ? { notes } : {}),
        ...(photoUrl ? { photoUrl } : {}),
        ...(photoBase64 ? { photoBase64 } : {}),
        ...(idempotencyKey ? { idempotencyKey } : {})
    };
}
function validateReportSpotPayload(payload) {
    if (!isRecord(payload)) {
        return null;
    }
    const spotId = asString(payload.spotId);
    const reason = asString(payload.reason);
    const details = typeof payload.details === "string" ? payload.details.trim() : undefined;
    const idempotencyKey = validateIdempotencyKey(payload.idempotencyKey);
    if (spotId.length === 0) {
        return null;
    }
    if (!allowedReportReasons.has(reason)) {
        return null;
    }
    if (details !== undefined && details.length > 320) {
        return null;
    }
    return {
        spotId,
        reason,
        ...(details ? { details } : {}),
        ...(idempotencyKey ? { idempotencyKey } : {})
    };
}
function validateModerateSpotPayload(payload) {
    if (!isRecord(payload)) {
        return null;
    }
    const spotId = asString(payload.spotId);
    const decision = asString(payload.decision);
    const adminEmail = asString(payload.adminEmail).toLowerCase();
    const decisionReason = typeof payload.decisionReason === "string"
        ? payload.decisionReason.trim()
        : undefined;
    if (spotId.length === 0) {
        return null;
    }
    if (!allowedModerationDecisions.has(decision)) {
        return null;
    }
    if (adminEmail.length === 0) {
        return null;
    }
    if (decisionReason !== undefined && decisionReason.length > 240) {
        return null;
    }
    if ((decision === "reject" || decision === "remove") &&
        (!decisionReason || decisionReason.length < 4)) {
        return null;
    }
    return {
        spotId,
        decision: decision,
        adminEmail,
        ...(decisionReason ? { decisionReason } : {})
    };
}
function buildDedupeKey(payload) {
    const normalizedTitle = normalizeText(payload.title).replace(/\s+/g, "-");
    return `${normalizedTitle}-${payload.lat.toFixed(5)}-${payload.lng.toFixed(5)}`;
}
async function detectPotentialDuplicate(payload) {
    const snapshot = await db
        .collection("studySpots")
        .where("status", "in", ["pending", "approved"])
        .limit(250)
        .get();
    for (const doc of snapshot.docs) {
        const data = doc.data();
        const existingLat = typeof data.lat === "number" ? data.lat : null;
        const existingLng = typeof data.lng === "number" ? data.lng : null;
        const existingTitle = typeof data.title === "string" ? data.title : "";
        if (existingLat === null || existingLng === null || existingTitle.length === 0) {
            continue;
        }
        const distanceMeters = haversineDistanceMeters(payload.lat, payload.lng, existingLat, existingLng);
        if (distanceMeters > DUPLICATE_DISTANCE_THRESHOLD_METERS) {
            continue;
        }
        const similarity = titleSimilarityScore(payload.title, existingTitle);
        if (similarity >= DUPLICATE_TITLE_SIMILARITY_THRESHOLD) {
            return true;
        }
    }
    return false;
}
function stripJpegExif(binary) {
    if (binary.length < 4 || binary[0] !== 0xff || binary[1] !== 0xd8) {
        return binary;
    }
    const chunks = [binary.subarray(0, 2)];
    let offset = 2;
    while (offset + 4 <= binary.length) {
        if (binary[offset] !== 0xff) {
            chunks.push(binary.subarray(offset));
            break;
        }
        const marker = binary[offset + 1];
        if (marker === 0xd9 || marker === 0xda) {
            chunks.push(binary.subarray(offset));
            break;
        }
        const segmentLength = binary.readUInt16BE(offset + 2);
        if (segmentLength < 2 || offset + 2 + segmentLength > binary.length) {
            chunks.push(binary.subarray(offset));
            break;
        }
        const segmentEnd = offset + 2 + segmentLength;
        const app1Marker = marker === 0xe1;
        const exifSignature = binary
            .subarray(offset + 4, Math.min(offset + 10, segmentEnd))
            .toString("ascii");
        const hasExifHeader = app1Marker && exifSignature === "Exif\x00\x00";
        if (!hasExifHeader) {
            chunks.push(binary.subarray(offset, segmentEnd));
        }
        offset = segmentEnd;
    }
    return Buffer.concat(chunks);
}
async function uploadSpotPhoto(spotId, photoBase64) {
    const binary = Buffer.from(photoBase64, "base64");
    if (binary.length === 0 || binary.length > 1_000_000) {
        throw new Error("Invalid photo payload size");
    }
    const sanitizedBinary = stripJpegExif(binary);
    const bucket = storage.bucket();
    const fileName = `spotPhotos/${spotId}/${Date.now()}-submission.jpg`;
    const file = bucket.file(fileName);
    await file.save(sanitizedBinary, {
        resumable: false,
        metadata: {
            contentType: "image/jpeg",
            cacheControl: "public,max-age=3600"
        }
    });
    return `https://storage.googleapis.com/${bucket.name}/${fileName}`;
}
async function writeModerationAudit(entry) {
    await db.collection(MODERATION_AUDIT_COLLECTION).add({
        spotId: entry.spotId,
        actorEmail: entry.actorEmail,
        decision: entry.decision,
        previousStatus: entry.previousStatus,
        nextStatus: entry.nextStatus,
        ...(entry.decisionReason ? { decisionReason: entry.decisionReason } : {}),
        createdAt: firestore_1.FieldValue.serverTimestamp()
    });
}
function extractStoragePathFromPhotoUrl(photoUrl) {
    try {
        const parsed = new URL(photoUrl);
        if (parsed.hostname === "storage.googleapis.com") {
            const pathParts = parsed.pathname.split("/").filter((value) => value.length > 0);
            if (pathParts.length >= 2 && pathParts[1] === "spotPhotos") {
                return pathParts.slice(1).join("/");
            }
        }
    }
    catch {
        // Continue with marker fallback.
    }
    const marker = "/spotPhotos/";
    const markerIndex = photoUrl.indexOf(marker);
    if (markerIndex >= 0) {
        const tail = photoUrl.slice(markerIndex + marker.length);
        return `spotPhotos/${tail}`;
    }
    return null;
}
async function collectReferencedPhotoPaths() {
    const snapshot = await db.collection("studySpots").get();
    const referencedPaths = new Set();
    for (const doc of snapshot.docs) {
        const data = doc.data();
        const photoUrl = typeof data.photoUrl === "string" ? data.photoUrl : "";
        if (!photoUrl) {
            continue;
        }
        const filePath = extractStoragePathFromPhotoUrl(photoUrl);
        if (filePath) {
            referencedPaths.add(filePath);
        }
    }
    return referencedPaths;
}
async function cleanupOrphanedPhotoFiles() {
    if (process.env.FUNCTIONS_EMULATOR === "true") {
        firebase_functions_1.logger.info("Skipping orphan photo cleanup in emulator environment");
        return 0;
    }
    const referencedPaths = await collectReferencedPhotoPaths();
    const bucket = storage.bucket();
    const [files] = await bucket.getFiles({ prefix: "spotPhotos/" });
    let deletedCount = 0;
    for (const file of files) {
        if (referencedPaths.has(file.name)) {
            continue;
        }
        const [metadata] = await file.getMetadata();
        const updatedAtMs = Date.parse(typeof metadata.updated === "string" ? metadata.updated : "");
        const isRecent = Number.isFinite(updatedAtMs) &&
            Date.now() - updatedAtMs < ORPHAN_PHOTO_GRACE_PERIOD_MS;
        if (isRecent) {
            continue;
        }
        await file.delete({ ignoreNotFound: true });
        deletedCount += 1;
    }
    return deletedCount;
}
exports.health = (0, https_1.onRequest)((_req, res) => {
    res.status(200).json({
        service: "mspot-functions",
        status: "ok"
    });
});
exports.approvedSpots = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "GET") {
        res.set("Allow", "GET");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const areaQuery = queryParamToString(req.query.area);
    if (areaQuery !== null &&
        areaQuery.length > 0 &&
        areaQuery !== "all" &&
        !allowedAreas.has(areaQuery)) {
        res.status(400).json({ error: "Invalid area filter" });
        return;
    }
    try {
        let query = db
            .collection("studySpots")
            .where("status", "==", "approved");
        if (areaQuery && areaQuery !== "all") {
            query = query.where("area", "==", areaQuery);
        }
        const snapshot = await query.get();
        res.status(200).json({
            spots: snapshot.docs.map((doc) => mapSpotSnapshot(doc))
        });
    }
    catch (error) {
        firebase_functions_1.logger.error("approvedSpots query failed", { error: asErrorMessage(error) });
        res.status(500).json({ error: "Unable to fetch approved spots" });
    }
});
exports.lookupSpots = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "POST") {
        res.set("Allow", "POST");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const payload = req.body;
    if (!isRecord(payload) || !Array.isArray(payload.ids)) {
        res.status(400).json({ error: "Invalid ids payload" });
        return;
    }
    const ids = payload.ids
        .filter((value) => typeof value === "string")
        .map((id) => id.trim())
        .filter((id) => id.length > 0)
        .slice(0, 64);
    if (ids.length === 0) {
        res.status(200).json({ spots: [] });
        return;
    }
    try {
        const snapshots = await Promise.all(ids.map((id) => db.collection("studySpots").doc(id).get()));
        const spots = snapshots
            .filter((snapshot) => snapshot.exists)
            .map((snapshot) => mapSpotSnapshot(snapshot));
        res.status(200).json({ spots });
    }
    catch (error) {
        firebase_functions_1.logger.error("lookupSpots failed", { error: asErrorMessage(error) });
        res.status(500).json({ error: "Unable to lookup spots" });
    }
});
exports.submitSpot = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "POST") {
        res.set("Allow", "POST");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    if (!(await enforceAppCheckOrRespond(req, res))) {
        return;
    }
    const payload = validateSubmitSpotPayload(req.body);
    if (payload === null) {
        res.status(400).json({ error: "Invalid submit spot payload" });
        return;
    }
    const clientIdentity = clientIdentityFromRequest({
        headers: req.headers,
        ip: req.ip
    });
    let idempotencyRef = null;
    let idempotencyFinalized = false;
    try {
        await enforceRateLimit({
            action: "submit",
            clientIdentity,
            limit: SUBMIT_RATE_LIMIT_PER_HOUR,
            windowMs: 60 * 60 * 1000
        });
        if (payload.photoBase64 || payload.photoUrl) {
            await enforceRateLimit({
                action: "photo-upload",
                clientIdentity,
                limit: PHOTO_UPLOAD_DAILY_LIMIT,
                windowMs: 24 * 60 * 60 * 1000
            });
        }
        const idempotencyKey = payload.idempotencyKey ?? buildDedupeKey(payload);
        const claim = await claimIdempotency("submitSpot", clientIdentity, idempotencyKey);
        if (claim.kind === "existing") {
            res.status(200).json({
                ...claim.response,
                idempotencyReplay: true
            });
            return;
        }
        idempotencyRef = claim.ref;
        const titleFilterResult = sanitizeProfanity(payload.title);
        const notesFilterResult = payload.notes
            ? sanitizeProfanity(payload.notes)
            : { cleaned: undefined, flagged: false };
        let potentialDuplicate = false;
        try {
            potentialDuplicate = await detectPotentialDuplicate({
                ...payload,
                title: titleFilterResult.cleaned
            });
        }
        catch (error) {
            firebase_functions_1.logger.warn("Duplicate detection failed", { error: asErrorMessage(error) });
        }
        const moderationFlags = {
            profanityFlagged: titleFilterResult.flagged || notesFilterResult.flagged,
            potentialDuplicate,
            outOfBounds: isOutOfCampusBounds(payload.lat, payload.lng),
            imageFlagged: evaluateImageModerationFlag(payload)
        };
        const docRef = db.collection("studySpots").doc();
        let photoUrl = payload.photoUrl;
        if (payload.photoBase64) {
            photoUrl = await uploadSpotPhoto(docRef.id, payload.photoBase64);
        }
        await docRef.set({
            title: titleFilterResult.cleaned,
            lat: payload.lat,
            lng: payload.lng,
            area: payload.area,
            tags: payload.tags,
            vibe: payload.vibe,
            ...(notesFilterResult.cleaned ? { notes: notesFilterResult.cleaned } : {}),
            ...(photoUrl ? { photoUrl } : {}),
            status: "pending",
            createdAt: firestore_1.FieldValue.serverTimestamp(),
            dedupeKey: buildDedupeKey(payload),
            reportCount: 0,
            moderationFlags
        });
        const responsePayload = {
            spotId: docRef.id,
            status: "pending",
            moderationFlags
        };
        await finalizeIdempotency(idempotencyRef, responsePayload);
        idempotencyFinalized = true;
        res.status(201).json(responsePayload);
    }
    catch (error) {
        if (idempotencyRef !== null && !idempotencyFinalized) {
            await abandonIdempotency(idempotencyRef);
        }
        const message = asErrorMessage(error);
        if (message.startsWith("rate-limit:")) {
            res.status(429).json({ error: "Rate limit exceeded. Try again soon." });
            return;
        }
        if (message === "idempotency-in-progress") {
            res.status(409).json({ error: "Duplicate submit already in progress" });
            return;
        }
        if (message === "invalid-idempotency-key") {
            res.status(400).json({ error: "Invalid idempotency key" });
            return;
        }
        firebase_functions_1.logger.error("submitSpot write failed", { error: message });
        res.status(500).json({ error: "Unable to submit spot" });
    }
});
exports.reportSpot = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "POST") {
        res.set("Allow", "POST");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    if (!(await enforceAppCheckOrRespond(req, res))) {
        return;
    }
    const payload = validateReportSpotPayload(req.body);
    if (payload === null) {
        res.status(400).json({ error: "Invalid report payload" });
        return;
    }
    const clientIdentity = clientIdentityFromRequest({
        headers: req.headers,
        ip: req.ip
    });
    const spotRef = db.collection("studySpots").doc(payload.spotId);
    let idempotencyRef = null;
    let idempotencyFinalized = false;
    try {
        await enforceRateLimit({
            action: "report",
            clientIdentity,
            limit: REPORT_RATE_LIMIT_PER_HOUR,
            windowMs: 60 * 60 * 1000
        });
        const fallbackKey = fallbackReportIdempotencyKey(payload);
        const idempotencyKey = payload.idempotencyKey ?? fallbackKey;
        const claim = await claimIdempotency("reportSpot", clientIdentity, idempotencyKey);
        if (claim.kind === "existing") {
            res.status(200).json({
                ...claim.response,
                idempotencyReplay: true
            });
            return;
        }
        idempotencyRef = claim.ref;
        let reportId = "";
        await db.runTransaction(async (tx) => {
            const spotSnapshot = await tx.get(spotRef);
            if (!spotSnapshot.exists) {
                throw new Error("spot-not-found");
            }
            const spotData = spotSnapshot.data() ?? {};
            const spotStatus = toSpotStatus(spotData.status);
            if (spotStatus === "removed") {
                throw new Error("spot-removed");
            }
            const reportRef = db.collection("reports").doc();
            reportId = reportRef.id;
            tx.set(reportRef, {
                spotId: payload.spotId,
                reason: payload.reason,
                ...(payload.details ? { details: payload.details } : {}),
                createdAt: firestore_1.FieldValue.serverTimestamp(),
                clientIdentity
            });
            tx.update(spotRef, { reportCount: firestore_1.FieldValue.increment(1) });
        });
        const responsePayload = {
            status: "reported",
            reportId
        };
        await finalizeIdempotency(idempotencyRef, responsePayload);
        idempotencyFinalized = true;
        res.status(201).json(responsePayload);
    }
    catch (error) {
        if (idempotencyRef !== null && !idempotencyFinalized) {
            await abandonIdempotency(idempotencyRef);
        }
        const message = asErrorMessage(error);
        if (message.startsWith("rate-limit:")) {
            res.status(429).json({ error: "Rate limit exceeded. Try again soon." });
            return;
        }
        if (message === "spot-not-found") {
            res.status(404).json({ error: "Spot not found" });
            return;
        }
        if (message === "spot-removed") {
            res.status(409).json({ error: "Cannot report a removed spot" });
            return;
        }
        if (message === "idempotency-in-progress") {
            res.status(409).json({ error: "Duplicate report already in progress" });
            return;
        }
        if (message === "invalid-idempotency-key") {
            res.status(400).json({ error: "Invalid idempotency key" });
            return;
        }
        firebase_functions_1.logger.error("reportSpot transaction failed", {
            error: message,
            spotId: payload.spotId
        });
        res.status(500).json({ error: "Unable to submit report" });
    }
});
exports.listPendingSpots = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "GET") {
        res.set("Allow", "GET");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const adminEmailRaw = queryParamToString(req.query.adminEmail) ?? "";
    const adminEmail = adminEmailRaw.toLowerCase();
    if (!isAllowlistedAdmin(adminEmail)) {
        res.status(403).json({ error: "Admin access denied" });
        return;
    }
    try {
        const snapshot = await db
            .collection("studySpots")
            .where("status", "==", "pending")
            .get();
        res.status(200).json({
            spots: snapshot.docs.map((doc) => mapSpotSnapshot(doc))
        });
    }
    catch (error) {
        firebase_functions_1.logger.error("listPendingSpots query failed", {
            error: asErrorMessage(error)
        });
        res.status(500).json({ error: "Unable to load pending spots" });
    }
});
exports.moderateSpot = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "POST") {
        res.set("Allow", "POST");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const payload = validateModerateSpotPayload(req.body);
    if (payload === null) {
        res.status(400).json({ error: "Invalid moderation payload" });
        return;
    }
    if (!isAllowlistedAdmin(payload.adminEmail)) {
        res.status(403).json({ error: "Admin access denied" });
        return;
    }
    const spotRef = db.collection("studySpots").doc(payload.spotId);
    try {
        const spotSnapshot = await spotRef.get();
        if (!spotSnapshot.exists) {
            res.status(404).json({ error: "Spot not found" });
            return;
        }
        const previousStatus = toSpotStatus(spotSnapshot.data()?.status);
        const nextStatus = payload.decision === "approve"
            ? "approved"
            : payload.decision === "remove"
                ? "removed"
                : "rejected";
        const updates = {
            status: nextStatus,
            reviewedAt: firestore_1.FieldValue.serverTimestamp(),
            reviewedBy: payload.adminEmail,
            ...(payload.decisionReason
                ? { decisionReason: payload.decisionReason }
                : { decisionReason: firestore_1.FieldValue.delete() })
        };
        await spotRef.update(updates);
        await writeModerationAudit({
            spotId: payload.spotId,
            actorEmail: payload.adminEmail,
            decision: payload.decision,
            previousStatus,
            nextStatus,
            ...(payload.decisionReason ? { decisionReason: payload.decisionReason } : {})
        });
        res.status(200).json({
            status: nextStatus,
            reviewedBy: payload.adminEmail,
            decision: payload.decision
        });
    }
    catch (error) {
        firebase_functions_1.logger.error("moderateSpot update failed", {
            error: asErrorMessage(error),
            spotId: payload.spotId,
            decision: payload.decision
        });
        res.status(500).json({ error: "Unable to moderate spot" });
    }
});
exports.moderationAudit = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "GET") {
        res.set("Allow", "GET");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const adminEmailRaw = queryParamToString(req.query.adminEmail) ?? "";
    const adminEmail = adminEmailRaw.toLowerCase();
    if (!isAllowlistedAdmin(adminEmail)) {
        res.status(403).json({ error: "Admin access denied" });
        return;
    }
    const rawLimit = Number.parseInt(queryParamToString(req.query.limit) ?? "25", 10);
    const limit = Number.isFinite(rawLimit)
        ? Math.min(100, Math.max(1, rawLimit))
        : 25;
    try {
        const snapshot = await db
            .collection(MODERATION_AUDIT_COLLECTION)
            .orderBy("createdAt", "desc")
            .limit(limit)
            .get();
        res.status(200).json({
            entries: snapshot.docs.map((doc) => mapAuditSnapshot(doc))
        });
    }
    catch (error) {
        firebase_functions_1.logger.error("moderationAudit query failed", {
            error: asErrorMessage(error)
        });
        res.status(500).json({ error: "Unable to load moderation audit" });
    }
});
exports.cleanupOrphanedPhotos = (0, scheduler_1.onSchedule)("every 24 hours", async () => {
    try {
        const deletedCount = await cleanupOrphanedPhotoFiles();
        firebase_functions_1.logger.info("cleanupOrphanedPhotos completed", { deletedCount });
    }
    catch (error) {
        firebase_functions_1.logger.error("cleanupOrphanedPhotos failed", {
            error: asErrorMessage(error)
        });
    }
});
exports.runPhotoCleanup = (0, https_1.onRequest)(async (req, res) => {
    if (req.method !== "POST") {
        res.set("Allow", "POST");
        res.status(405).json({ error: "Method not allowed" });
        return;
    }
    const adminEmailRaw = queryParamToString(req.body?.adminEmail) ?? "";
    const adminEmail = adminEmailRaw.toLowerCase();
    if (!isAllowlistedAdmin(adminEmail)) {
        res.status(403).json({ error: "Admin access denied" });
        return;
    }
    try {
        const deletedCount = await cleanupOrphanedPhotoFiles();
        res.status(200).json({ deletedCount });
    }
    catch (error) {
        firebase_functions_1.logger.error("runPhotoCleanup failed", { error: asErrorMessage(error) });
        res.status(500).json({ error: "Unable to clean orphaned photos" });
    }
});
