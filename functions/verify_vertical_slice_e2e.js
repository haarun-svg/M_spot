async function requestJson(url, { method = "GET", payload = null } = {}) {
  const options = {
    method,
    headers: {
      "Content-Type": "application/json"
    }
  };

  if (payload !== null) {
    options.body = JSON.stringify(payload);
  }

  const response = await fetch(url, options);
  const responseBody = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new Error(
      `Request to ${url} failed (${response.status}): ${JSON.stringify(responseBody)}`
    );
  }

  return responseBody;
}

async function main() {
  const projectId = process.env.MSPOT_FIREBASE_PROJECT || "mspot-dev";
  const adminEmail = process.env.MSPOT_ADMIN_EMAIL || "admin@mspot.dev";
  const baseUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;

  const submitPayload = {
    title: "Vertical Slice Loop Spot",
    lat: 42.2784,
    lng: -83.7375,
    area: "central",
    tags: ["quiet"],
    vibe: "low_key",
    notes: "Created by verify_vertical_slice_e2e.js"
  };

  const submitResponse = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: submitPayload
  });

  if (typeof submitResponse.spotId !== "string" || submitResponse.spotId.length === 0) {
    throw new Error(`submitSpot response missing spotId: ${JSON.stringify(submitResponse)}`);
  }

  const spotId = submitResponse.spotId;

  const pendingResponse = await requestJson(
    `${baseUrl}/listPendingSpots?adminEmail=${encodeURIComponent(adminEmail)}`
  );
  const pendingSpots = Array.isArray(pendingResponse.spots) ? pendingResponse.spots : [];
  if (!pendingSpots.some((spot) => spot.id === spotId)) {
    throw new Error(`Expected ${spotId} in pending queue`);
  }

  await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "approve",
      adminEmail,
      decisionReason: "Verified by vertical-slice emulator test"
    }
  });

  const approvedResponse = await requestJson(`${baseUrl}/approvedSpots?area=all`);
  const approvedSpots = Array.isArray(approvedResponse.spots) ? approvedResponse.spots : [];
  if (!approvedSpots.some((spot) => spot.id === spotId)) {
    throw new Error(`Expected approved list to contain ${spotId}`);
  }

  console.log(`vertical slice e2e passed (spotId=${spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
