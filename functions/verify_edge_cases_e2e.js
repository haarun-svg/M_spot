const { getApps, initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");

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
  const outsiderEmail = "outsider@mspot.dev";
  const baseUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;

  if (getApps().length === 0) {
    initializeApp({ projectId });
  }
  const db = getFirestore();

  const unauthorizedPending = await requestJson(
    `${baseUrl}/listPendingSpots?adminEmail=${encodeURIComponent(outsiderEmail)}`
  );
  expect(
    unauthorizedPending.status === 403,
    `non-allowlisted pending list expected 403, got ${unauthorizedPending.status}`
  );

  const unauthorizedAudit = await requestJson(
    `${baseUrl}/moderationAudit?adminEmail=${encodeURIComponent(outsiderEmail)}`
  );
  expect(
    unauthorizedAudit.status === 403,
    `non-allowlisted moderation audit expected 403, got ${unauthorizedAudit.status}`
  );

  const unauthorizedCleanup = await requestJson(`${baseUrl}/runPhotoCleanup`, {
    method: "POST",
    payload: { adminEmail: outsiderEmail }
  });
  expect(
    unauthorizedCleanup.status === 403,
    `non-allowlisted cleanup expected 403, got ${unauthorizedCleanup.status}`
  );

  const invalidSubmit = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: {
      title: "Invalid enum",
      lat: 42.278,
      lng: -83.738,
      area: "central",
      tags: [],
      vibe: "super_loud"
    }
  });
  expect(invalidSubmit.status === 400, `invalid submit enum expected 400, got ${invalidSubmit.status}`);

  const idempotencyKey = `edge-submit-${Date.now()}`;
  const submitResult = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: {
      title: "Edge Case Validation Spot",
      lat: 42.2792,
      lng: -83.7386,
      area: "central",
      tags: ["edge"],
      vibe: "moderate",
      idempotencyKey
    }
  });
  expect(submitResult.status === 201, `submit expected 201, got ${submitResult.status}`);
  const spotId = submitResult.body.spotId;
  expect(typeof spotId === "string" && spotId.length > 0, "submit result missing spotId");

  const submitReplay = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: {
      title: "Edge Case Validation Spot",
      lat: 42.2792,
      lng: -83.7386,
      area: "central",
      tags: ["edge"],
      vibe: "moderate",
      idempotencyKey
    }
  });
  expect(submitReplay.status === 200, `submit replay expected 200, got ${submitReplay.status}`);
  expect(submitReplay.body.idempotencyReplay === true, "submit replay missing idempotencyReplay");

  const createdSnapshot = await db.collection("studySpots").doc(spotId).get();
  const createdData = createdSnapshot.data() || {};
  expect(createdData.createdAt && typeof createdData.createdAt.toDate === "function", "createdAt is not a server timestamp");

  const unauthorizedModeration = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "approve",
      adminEmail: outsiderEmail
    }
  });
  expect(
    unauthorizedModeration.status === 403,
    `unauthorized moderation expected 403, got ${unauthorizedModeration.status}`
  );

  const invalidModerationDecision = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "invalid",
      adminEmail
    }
  });
  expect(
    invalidModerationDecision.status === 400,
    `invalid moderation decision expected 400, got ${invalidModerationDecision.status}`
  );

  const approveResult = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "approve",
      adminEmail
    }
  });
  expect(approveResult.status === 200, `approve expected 200, got ${approveResult.status}`);

  const reviewedSnapshot = await db.collection("studySpots").doc(spotId).get();
  const reviewedData = reviewedSnapshot.data() || {};
  expect(reviewedData.reviewedAt && typeof reviewedData.reviewedAt.toDate === "function", "reviewedAt is not a server timestamp");

  const invalidReport = await requestJson(`${baseUrl}/reportSpot`, {
    method: "POST",
    payload: {
      spotId,
      reason: "invalid_reason"
    }
  });
  expect(invalidReport.status === 400, `invalid report enum expected 400, got ${invalidReport.status}`);

  const reportCount = 8;
  const reportCalls = [];
  for (let index = 0; index < reportCount; index += 1) {
    reportCalls.push(
      requestJson(`${baseUrl}/reportSpot`, {
        method: "POST",
        payload: {
          spotId,
          reason: "other",
          details: `edge-report-${index}`,
          idempotencyKey: `edge-report-${spotId}-${index}-${Date.now()}`
        }
      })
    );
  }
  const reportResponses = await Promise.all(reportCalls);
  for (const response of reportResponses) {
    expect(response.status === 201, `concurrent report expected 201, got ${response.status}`);
  }

  const lookupAfterReports = await requestJson(`${baseUrl}/lookupSpots`, {
    method: "POST",
    payload: { ids: [spotId] }
  });
  expect(lookupAfterReports.status === 200, `lookup expected 200, got ${lookupAfterReports.status}`);
  const lookedUpSpot = Array.isArray(lookupAfterReports.body.spots)
    ? lookupAfterReports.body.spots.find((spot) => spot.id === spotId)
    : null;
  expect(Boolean(lookedUpSpot), "lookup missing spot after reports");
  expect(
    lookedUpSpot.reportCount === reportCount,
    `reportCount expected ${reportCount}, got ${lookedUpSpot.reportCount}`
  );

  const removeResult = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId,
      decision: "remove",
      adminEmail,
      decisionReason: "edge-case removal verification"
    }
  });
  expect(removeResult.status === 200, `remove expected 200, got ${removeResult.status}`);

  const approvedAfterRemoval = await requestJson(`${baseUrl}/approvedSpots?area=all`);
  expect(approvedAfterRemoval.status === 200, `approvedSpots expected 200, got ${approvedAfterRemoval.status}`);
  expect(
    !approvedAfterRemoval.body.spots.some((spot) => spot.id === spotId),
    "removed spot leaked into approved query path"
  );

  console.log(`edge-case e2e passed (spotId=${spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
