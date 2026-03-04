const { getApps, initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");

async function main() {
  const projectId = process.env.MSPOT_FIREBASE_PROJECT || "mspot-dev";
  const endpoint = `http://127.0.0.1:5001/${projectId}/us-central1/submitSpot`;

  const payload = {
    title: "E2E Submit Spot",
    lat: 42.2791,
    lng: -83.7398,
    area: "central",
    tags: ["quiet", "outlets"],
    vibe: "low_key",
    notes: "E2E validation for pending write and server timestamp."
  };

  const response = await fetch(endpoint, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload)
  });

  const responseBody = await response.json().catch(() => ({}));
  if (response.status !== 201) {
    throw new Error(
      `submitSpot expected 201 but got ${response.status}: ${JSON.stringify(responseBody)}`
    );
  }

  const spotId = responseBody.spotId;
  if (typeof spotId !== "string" || spotId.length === 0) {
    throw new Error(`submitSpot response missing spotId: ${JSON.stringify(responseBody)}`);
  }

  if (getApps().length === 0) {
    initializeApp({ projectId });
  }

  const db = getFirestore();
  const snapshot = await db.collection("studySpots").doc(spotId).get();
  if (!snapshot.exists) {
    throw new Error(`studySpots/${spotId} was not found after submitSpot`);
  }

  const data = snapshot.data() || {};
  if (data.status !== "pending") {
    throw new Error(`Expected status pending, got ${JSON.stringify(data.status)}`);
  }

  if (!data.createdAt || typeof data.createdAt.toDate !== "function") {
    throw new Error(`Expected createdAt timestamp, got ${JSON.stringify(data.createdAt)}`);
  }

  console.log(`submitSpot E2E check passed (spotId=${spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
