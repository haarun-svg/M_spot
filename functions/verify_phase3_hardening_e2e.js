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

  return {
    status: response.status,
    body: responseBody
  };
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

  const submitPayload = {
    title: "shit duplicate candidate",
    lat: 42.3345,
    lng: -83.705,
    area: "north",
    tags: ["quiet"],
    vibe: "moderate",
    notes: "damn this should trigger profanity filtering",
    photoUrl: "https://example.com/sample.jpg",
    idempotencyKey: "phase3-submit-idempotency"
  };

  const submitFirst = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: submitPayload
  });

  expect(submitFirst.status === 201, `submitSpot expected 201, got ${submitFirst.status}`);
  expect(typeof submitFirst.body.spotId === "string", "submitSpot missing spotId");
  expect(submitFirst.body.moderationFlags?.profanityFlagged === true, "profanity flag missing");
  expect(submitFirst.body.moderationFlags?.outOfBounds === true, "out-of-bounds flag missing");
  expect(submitFirst.body.moderationFlags?.imageFlagged === true, "image flag missing");

  const submitSecond = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: submitPayload
  });
  expect(submitSecond.status === 200, `submit replay expected 200, got ${submitSecond.status}`);
  expect(submitSecond.body.idempotencyReplay === true, "submit replay did not set idempotencyReplay");

  const spotId = submitFirst.body.spotId;

  const pendingQueue = await requestJson(
    `${baseUrl}/listPendingSpots?adminEmail=${encodeURIComponent(adminEmail)}`
  );
  expect(pendingQueue.status === 200, `listPendingSpots failed: ${pendingQueue.status}`);
  const pendingSpot = (pendingQueue.body.spots || []).find((spot) => spot.id === spotId);
  expect(Boolean(pendingSpot), `pending queue missing ${spotId}`);

  const rejectResult = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "reject",
      adminEmail,
      decisionReason: "flagged content in e2e phase3"
    }
  });
  expect(rejectResult.status === 200, `moderateSpot expected 200, got ${rejectResult.status}`);

  const auditResult = await requestJson(
    `${baseUrl}/moderationAudit?adminEmail=${encodeURIComponent(adminEmail)}&limit=30`
  );
  expect(auditResult.status === 200, `moderationAudit expected 200, got ${auditResult.status}`);
  const matchingAudit = (auditResult.body.entries || []).find((entry) => entry.spotId === spotId);
  expect(Boolean(matchingAudit), "moderation audit entry missing");

  const reportPayload = {
    spotId,
    reason: "duplicate",
    details: "phase3 duplicate request protection check",
    idempotencyKey: "phase3-report-idempotency"
  };

  const reportFirst = await requestJson(`${baseUrl}/reportSpot`, {
    method: "POST",
    payload: reportPayload
  });
  expect(reportFirst.status === 201, `reportSpot expected 201, got ${reportFirst.status}`);

  const reportSecond = await requestJson(`${baseUrl}/reportSpot`, {
    method: "POST",
    payload: reportPayload
  });
  expect(reportSecond.status === 200, `report replay expected 200, got ${reportSecond.status}`);
  expect(reportSecond.body.idempotencyReplay === true, "report replay missing idempotencyReplay");

  const lookupResult = await requestJson(`${baseUrl}/lookupSpots`, {
    method: "POST",
    payload: { ids: [spotId] }
  });
  expect(lookupResult.status === 200, `lookupSpots expected 200, got ${lookupResult.status}`);
  const lookedUpSpot = lookupResult.body.spots?.[0];
  expect(lookedUpSpot?.reportCount === 1, "reportCount should only increment once");

  const cleanupResult = await requestJson(`${baseUrl}/runPhotoCleanup`, {
    method: "POST",
    payload: { adminEmail }
  });
  expect(cleanupResult.status === 200, `runPhotoCleanup expected 200, got ${cleanupResult.status}`);

  console.log(`phase3 hardening e2e passed (spotId=${spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
