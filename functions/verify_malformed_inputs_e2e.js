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

  const invalidSubmit = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: {
      title: "x",
      lat: 42.2,
      lng: -83.7,
      area: "mars",
      tags: [],
      vibe: "loud"
    }
  });
  expect(invalidSubmit.status === 400, `invalid submit expected 400, got ${invalidSubmit.status}`);

  const noPhotoSubmit = await requestJson(`${baseUrl}/submitSpot`, {
    method: "POST",
    payload: {
      title: "No Photo Validation Spot",
      lat: 42.279,
      lng: -83.738,
      area: "central",
      tags: ["validation"],
      vibe: "low_key",
      idempotencyKey: `no-photo-${Date.now()}`
    }
  });
  expect(noPhotoSubmit.status === 201, `no photo submit expected 201, got ${noPhotoSubmit.status}`);
  expect(typeof noPhotoSubmit.body.spotId === "string", "no photo submit missing spotId");

  const invalidReport = await requestJson(`${baseUrl}/reportSpot`, {
    method: "POST",
    payload: {
      spotId: noPhotoSubmit.body.spotId,
      reason: "not_a_reason"
    }
  });
  expect(invalidReport.status === 400, `invalid report expected 400, got ${invalidReport.status}`);

  const invalidModeration = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId: noPhotoSubmit.body.spotId,
      decision: "maybe",
      adminEmail
    }
  });
  expect(invalidModeration.status === 400, `invalid moderation expected 400, got ${invalidModeration.status}`);

  const rejectWithoutReason = await requestJson(`${baseUrl}/moderateSpot`, {
    method: "POST",
    payload: {
      spotId: noPhotoSubmit.body.spotId,
      decision: "reject",
      adminEmail
    }
  });
  expect(rejectWithoutReason.status === 400, `reject without reason expected 400, got ${rejectWithoutReason.status}`);

  const invalidAreaFilter = await requestJson(`${baseUrl}/approvedSpots?area=invalid_filter`);
  expect(invalidAreaFilter.status === 400, `invalid area filter expected 400, got ${invalidAreaFilter.status}`);

  console.log(`malformed input e2e passed (spotId=${noPhotoSubmit.body.spotId})`);
}

main().catch((error) => {
  const message = error instanceof Error ? error.message : String(error);
  console.error(`ERROR: ${message}`);
  process.exit(1);
});
