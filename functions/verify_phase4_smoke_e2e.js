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
      `Request failed ${response.status} for ${url}: ${JSON.stringify(responseBody)}`
    );
  }

  return responseBody;
}

function expect(condition, message) {
  if (!condition) {
    throw new Error(message);
  }
}

async function main() {
  const projectId = process.env.MSPOT_FIREBASE_PROJECT || "mspot-dev";
  const adminEmail = process.env.MSPOT_ADMIN_EMAIL || "admin@mspot.dev";
  const baseUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;

  const approvedBefore = await requestJson(`${baseUrl}/approvedSpots?area=all`);
  expect(Array.isArray(approvedBefore.spots), "browse smoke: approved spots payload invalid");

  const submitPayload = {
    title: "Phase 4 Smoke Spot",
    lat: 42.2798,
    lng: -83.7388,
    area: "central",
    tags: ["smoke"],
    vibe: "moderate",
    notes: "Created by verify_phase4_smoke_e2e.js",
    idempotencyKey: `phase4-smoke-submit-${Date.now()}`
  };

  const submitResult = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: submitPayload
  });
  expect(typeof submitResult.spotId === "string", "submit smoke: missing spotId");

  const pending = await requestJson(
    `${baseUrl}/listPendingSpots?adminEmail=${encodeURIComponent(adminEmail)}`
  );
  expect(
    Array.isArray(pending.spots) && pending.spots.some((spot) => spot.id === submitResult.spotId),
    "approve smoke: pending queue does not include submitted spot"
  );

  await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId: submitResult.spotId,
      decision: "approve",
      adminEmail
    }
  });

  const approvedAfter = await requestJson(`${baseUrl}/approvedSpots?area=all`);
  expect(
    Array.isArray(approvedAfter.spots) &&
      approvedAfter.spots.some((spot) => spot.id === submitResult.spotId),
    "approve smoke: approved list missing moderated spot"
  );

  const lookup = await requestJson(`${baseUrl}/lookupSpots`, {
    method: "POST",
    payload: { ids: [submitResult.spotId] }
  });
  expect(
    Array.isArray(lookup.spots) && lookup.spots.some((spot) => spot.id === submitResult.spotId),
    "favorite smoke: lookupSpots did not return submitted spot"
  );

  const reportResult = await requestJson(`${baseUrl}/reportSpot`, {
    method: "POST",
    payload: {
      spotId: submitResult.spotId,
      reason: "other",
      details: "phase4 smoke report",
      idempotencyKey: `phase4-smoke-report-${Date.now()}`
    }
  });
  expect(reportResult.status === "reported", "report smoke: expected reported status");

  console.log(`phase4 smoke e2e passed (spotId=${submitResult.spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
