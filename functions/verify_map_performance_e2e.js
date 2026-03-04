const { getApps, initializeApp } = require("firebase-admin/app");
const { FieldValue, getFirestore } = require("firebase-admin/firestore");

function expect(condition, message) {
  if (!condition) {
    throw new Error(message);
  }
}

async function requestJson(url) {
  const response = await fetch(url);
  const responseBody = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new Error(
      `Request failed ${response.status} for ${url}: ${JSON.stringify(responseBody)}`
    );
  }

  return responseBody;
}

async function seedApprovedDataset(db, count) {
  const now = Date.now();
  const writtenIds = [];
  let batch = db.batch();
  let inBatch = 0;

  for (let index = 0; index < count; index += 1) {
    const docRef = db.collection("studySpots").doc();
    writtenIds.push(docRef.id);

    const area = index % 3 === 0 ? "central" : index % 3 === 1 ? "north" : "downtown";
    batch.set(docRef, {
      title: `Perf Spot ${index}`,
      lat: 42.24 + (index % 70) * 0.001,
      lng: -83.77 + (index % 70) * 0.001,
      area,
      tags: ["performance"],
      vibe: "moderate",
      status: "approved",
      createdAt: FieldValue.serverTimestamp(),
      dedupeKey: `perf-${now}-${index}`,
      reportCount: 0,
      perfScenario: true,
      perfBatch: now
    });

    inBatch += 1;
    if (inBatch >= 400) {
      await batch.commit();
      batch = db.batch();
      inBatch = 0;
    }
  }

  if (inBatch > 0) {
    await batch.commit();
  }

  return writtenIds;
}

async function cleanupDataset(db, ids) {
  let batch = db.batch();
  let inBatch = 0;

  for (const id of ids) {
    batch.delete(db.collection("studySpots").doc(id));
    inBatch += 1;

    if (inBatch >= 400) {
      await batch.commit();
      batch = db.batch();
      inBatch = 0;
    }
  }

  if (inBatch > 0) {
    await batch.commit();
  }
}

async function main() {
  const projectId = process.env.MSPOT_FIREBASE_PROJECT || "mspot-dev";
  const baseUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;
  const datasetSize = Number.parseInt(process.env.MSPOT_PERF_DATASET_SIZE || "450", 10);

  if (getApps().length === 0) {
    initializeApp({ projectId });
  }
  const db = getFirestore();

  const seededIds = await seedApprovedDataset(db, datasetSize);
  try {
    const startedAt = Date.now();
    const response = await requestJson(`${baseUrl}/approvedSpots?area=all`);
    const durationMs = Date.now() - startedAt;
    const returnedCount = Array.isArray(response.spots) ? response.spots.length : 0;

    expect(returnedCount >= datasetSize, `Expected at least ${datasetSize} approved spots`);
    expect(durationMs < 2500, `approvedSpots query exceeded threshold: ${durationMs}ms`);

    console.log(
      `map performance e2e passed (dataset=${datasetSize}, durationMs=${durationMs}, returned=${returnedCount})`
    );
  } finally {
    await cleanupDataset(db, seededIds);
  }
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
