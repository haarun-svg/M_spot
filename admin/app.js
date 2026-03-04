import { initializeApp } from "https://www.gstatic.com/firebasejs/10.12.5/firebase-app.js";
import {
  getAuth,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut
} from "https://www.gstatic.com/firebasejs/10.12.5/firebase-auth.js";

const ALLOWLIST_PATH = "../infra/firebase/admin_allowlist.txt";
const FUNCTION_REGION = "us-central1";

const loginPanel = document.getElementById("login-panel");
const adminPanel = document.getElementById("admin-panel");
const loginForm = document.getElementById("admin-login-form");
const loginButton = document.getElementById("admin-login-button");
const signoutButton = document.getElementById("admin-signout-button");
const emailInput = document.getElementById("admin-email");
const passwordInput = document.getElementById("admin-password");
const statusText = document.getElementById("login-status");
const adminEmailLabel = document.getElementById("admin-email-label");

const queueStatusText = document.getElementById("queue-status");
const queueRefreshButton = document.getElementById("queue-refresh-button");
const pendingQueueElement = document.getElementById("pending-queue");

const detailEmptyState = document.getElementById("detail-empty-state");
const pendingDetail = document.getElementById("pending-detail");
const detailTitle = document.getElementById("detail-title");
const detailArea = document.getElementById("detail-area");
const detailVibe = document.getElementById("detail-vibe");
const detailNotes = document.getElementById("detail-notes");
const detailFlags = document.getElementById("detail-flags");
const detailCoordinates = document.getElementById("detail-coordinates");
const detailMapPreview = document.getElementById("detail-map-preview");
const moderationReasonInput = document.getElementById("decision-reason");
const approveButton = document.getElementById("approve-button");
const rejectButton = document.getElementById("reject-button");
const removeButton = document.getElementById("remove-button");
const moderationStatus = document.getElementById("moderation-status");

const auditStatusText = document.getElementById("audit-status");
const auditListElement = document.getElementById("audit-list");

let functionsBaseUrl = "";
let activeAdminEmail = "";
let currentPendingSpots = [];
let selectedSpotId = "";
let currentAuditEntries = [];
let hadActiveAdminSession = false;

function normalizeEmail(rawEmail) {
  return rawEmail.trim().toLowerCase();
}

function setStatus(message, isError = false) {
  statusText.textContent = message;
  statusText.classList.toggle("error", isError);
}

function setQueueStatus(message) {
  queueStatusText.textContent = message;
}

function setAuditStatus(message) {
  auditStatusText.textContent = message;
}

function setModerationStatus(message, state = "") {
  moderationStatus.textContent = message;
  moderationStatus.classList.remove("error", "success");
  if (state) {
    moderationStatus.classList.add(state);
  }
}

function trackAdminEvent(eventName, payload = {}) {
  console.info(`[analytics] ${eventName}`, payload);
}

function setLoginPending(isPending) {
  loginButton.disabled = isPending;
  emailInput.disabled = isPending;
  passwordInput.disabled = isPending;
}

function setModerationPending(isPending) {
  approveButton.disabled = isPending;
  rejectButton.disabled = isPending;
  removeButton.disabled = isPending;
  moderationReasonInput.disabled = isPending;
}

function parseAllowlistText(rawText) {
  return rawText
    .split(/\r?\n/u)
    .map((line) => normalizeEmail(line))
    .filter((line) => line.length > 0 && !line.startsWith("#"));
}

function parseAllowlistFromWindow() {
  if (!Array.isArray(window.MSPOT_ADMIN_ALLOWLIST)) {
    return null;
  }

  return window.MSPOT_ADMIN_ALLOWLIST
    .map((entry) => typeof entry === "string" ? normalizeEmail(entry) : "")
    .filter((entry) => entry.length > 0);
}

async function loadAllowlist() {
  const fromWindow = parseAllowlistFromWindow();
  if (fromWindow !== null) {
    return new Set(fromWindow);
  }

  const response = await fetch(ALLOWLIST_PATH, { cache: "no-store" });
  if (!response.ok) {
    throw new Error(`Unable to load admin allowlist at ${ALLOWLIST_PATH}`);
  }

  const rawText = await response.text();
  return new Set(parseAllowlistText(rawText));
}

function resolveFunctionsBaseUrl(projectId) {
  if (window.MSPOT_ADMIN_USE_EMULATORS === true) {
    return `http://127.0.0.1:5001/${projectId}/${FUNCTION_REGION}`;
  }

  return `https://${FUNCTION_REGION}-${projectId}.cloudfunctions.net`;
}

async function requestJson(path, { method = "GET", payload = null } = {}) {
  const options = {
    method,
    headers: {
      "Content-Type": "application/json"
    }
  };

  if (payload !== null) {
    options.body = JSON.stringify(payload);
  }

  const response = await fetch(`${functionsBaseUrl}/${path}`, options);
  const responseBody = await response.json().catch(() => ({}));
  if (!response.ok) {
    const error = typeof responseBody.error === "string"
      ? responseBody.error
      : `Request failed (${response.status})`;
    throw new Error(error);
  }

  return responseBody;
}

function showAuthorizedState(adminEmail) {
  loginPanel.hidden = true;
  adminPanel.hidden = false;
  adminEmailLabel.textContent = `Signed in as: ${adminEmail}`;
  setStatus("Admin access confirmed.");
}

function showSignedOutState() {
  adminPanel.hidden = true;
  loginPanel.hidden = false;
  currentPendingSpots = [];
  selectedSpotId = "";
  currentAuditEntries = [];
  pendingQueueElement.innerHTML = "";
  auditListElement.innerHTML = "";
  setQueueStatus("Sign in to load pending spots.");
  setAuditStatus("Sign in to load moderation audit.");
}

function selectedSpot() {
  return currentPendingSpots.find((spot) => spot.id === selectedSpotId) || null;
}

function extractFlagLabels(spot) {
  const labels = [];
  const flags = spot && typeof spot.moderationFlags === "object" && spot.moderationFlags
    ? spot.moderationFlags
    : {};

  if (flags.profanityFlagged === true) {
    labels.push("Profanity");
  }
  if (flags.potentialDuplicate === true) {
    labels.push("Potential duplicate");
  }
  if (flags.outOfBounds === true) {
    labels.push("Out of bounds");
  }
  if (flags.imageFlagged === true) {
    labels.push("Image review");
  }

  return labels;
}

function renderFlagPills(labels) {
  if (labels.length === 0) {
    return "No moderation flags.";
  }

  return labels
    .map((label) => `<span class="flag-pill">${label}</span>`)
    .join("");
}

function renderMapPreview(spot) {
  const latMin = 42.24;
  const latMax = 42.31;
  const lngMin = -83.77;
  const lngMax = -83.70;

  const normalizedX = (spot.lng - lngMin) / (lngMax - lngMin);
  const normalizedY = 1 - (spot.lat - latMin) / (latMax - latMin);

  const pinLeft = Math.min(95, Math.max(5, normalizedX * 100));
  const pinTop = Math.min(92, Math.max(8, normalizedY * 100));

  detailMapPreview.style.setProperty("--marker-left", `${pinLeft}%`);
  detailMapPreview.style.setProperty("--marker-top", `${pinTop}%`);
}

function renderPendingDetail() {
  const spot = selectedSpot();
  if (!spot) {
    pendingDetail.hidden = true;
    detailEmptyState.hidden = false;
    setModerationStatus("");
    return;
  }

  const flagLabels = extractFlagLabels(spot);

  detailEmptyState.hidden = true;
  pendingDetail.hidden = false;
  detailTitle.textContent = spot.title || "Untitled spot";
  detailArea.textContent = `Area: ${(spot.area || "unknown").toUpperCase()}`;
  detailVibe.textContent = `Vibe: ${spot.vibe || "unknown"}`;
  detailNotes.textContent = `Notes: ${spot.notes || "No notes provided."}`;
  detailFlags.innerHTML = renderFlagPills(flagLabels);
  detailCoordinates.textContent = `Lat ${spot.lat.toFixed(4)}, Lng ${spot.lng.toFixed(4)}`;
  renderMapPreview(spot);
}

function renderQueue() {
  pendingQueueElement.innerHTML = "";

  if (currentPendingSpots.length === 0) {
    const item = document.createElement("li");
    item.textContent = "No pending spots right now.";
    pendingQueueElement.appendChild(item);
    selectedSpotId = "";
    renderPendingDetail();
    return;
  }

  if (!currentPendingSpots.some((spot) => spot.id === selectedSpotId)) {
    selectedSpotId = currentPendingSpots[0].id;
  }

  for (const spot of currentPendingSpots) {
    const item = document.createElement("li");
    const button = document.createElement("button");
    const flagLabels = extractFlagLabels(spot);
    const flagSuffix = flagLabels.length > 0 ? ` • ${flagLabels.length} flags` : "";

    button.type = "button";
    button.classList.toggle("active", spot.id === selectedSpotId);
    button.innerHTML = `<strong>${spot.title || "Untitled spot"}</strong><br><small>${(spot.area || "unknown").toUpperCase()}${flagSuffix}</small>`;
    button.addEventListener("click", () => {
      selectedSpotId = spot.id;
      renderQueue();
    });
    item.appendChild(button);
    pendingQueueElement.appendChild(item);
  }

  renderPendingDetail();
}

function renderAudit() {
  auditListElement.innerHTML = "";

  if (currentAuditEntries.length === 0) {
    const item = document.createElement("li");
    item.textContent = "No moderation activity yet.";
    auditListElement.appendChild(item);
    return;
  }

  for (const entry of currentAuditEntries) {
    const item = document.createElement("li");
    const createdAt = typeof entry.createdAt === "string"
      ? new Date(entry.createdAt).toLocaleString()
      : "unknown time";
    const reason = entry.decisionReason
      ? `<br><small>Reason: ${entry.decisionReason}</small>`
      : "";

    item.innerHTML = `
      <strong>${entry.nextStatus || "unknown"}</strong> for ${entry.spotId || "unknown spot"}
      <br>
      <small>${entry.actorEmail || "unknown admin"} • ${createdAt}</small>
      ${reason}
    `;
    auditListElement.appendChild(item);
  }
}

async function loadPendingQueue() {
  if (!activeAdminEmail) {
    return;
  }

  setQueueStatus("Loading pending spots...");
  queueRefreshButton.disabled = true;

  try {
    const payload = await requestJson(
      `listPendingSpots?adminEmail=${encodeURIComponent(activeAdminEmail)}`
    );
    currentPendingSpots = Array.isArray(payload.spots) ? payload.spots : [];
    setQueueStatus(`Pending spots: ${currentPendingSpots.length}`);
    renderQueue();
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    setQueueStatus(`Unable to load pending spots: ${message}`);
  } finally {
    queueRefreshButton.disabled = false;
  }
}

async function loadModerationAudit() {
  if (!activeAdminEmail) {
    return;
  }

  setAuditStatus("Loading audit activity...");

  try {
    const payload = await requestJson(
      `moderationAudit?adminEmail=${encodeURIComponent(activeAdminEmail)}&limit=25`
    );
    currentAuditEntries = Array.isArray(payload.entries) ? payload.entries : [];
    setAuditStatus(`Audit entries: ${currentAuditEntries.length}`);
    renderAudit();
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    setAuditStatus(`Unable to load moderation audit: ${message}`);
  }
}

async function moderateSelectedSpot(decision) {
  const spot = selectedSpot();
  if (!spot) {
    setModerationStatus("Pick a spot from the pending queue.", "error");
    return;
  }

  const decisionReason = moderationReasonInput.value.trim();
  if ((decision === "reject" || decision === "remove") && decisionReason.length < 4) {
    setModerationStatus("Reason is required for reject/remove actions.", "error");
    return;
  }

  setModerationPending(true);
  setModerationStatus("Saving moderation decision...");

  try {
    await requestJson("moderateSpot", {
      method: "POST",
      payload: {
        spotId: spot.id,
        decision,
        adminEmail: activeAdminEmail,
        decisionReason: decisionReason || undefined
      }
    });

    moderationReasonInput.value = "";
    setModerationStatus(
      decision === "approve"
        ? "Spot approved."
        : decision === "remove"
          ? "Spot removed."
          : "Spot rejected.",
      "success"
    );

    if (decision === "approve") {
      trackAdminEvent("admin_approved", { spotId: spot.id });
    } else if (decision === "reject") {
      trackAdminEvent("admin_rejected", { spotId: spot.id });
    } else {
      trackAdminEvent("admin_removed", { spotId: spot.id });
    }

    await Promise.all([loadPendingQueue(), loadModerationAudit()]);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    setModerationStatus(`Moderation failed: ${message}`, "error");
  } finally {
    setModerationPending(false);
  }
}

async function bootstrap() {
  if (!loginForm || !statusText || !loginButton || !signoutButton) {
    return;
  }

  const firebaseConfig = window.MSPOT_ADMIN_FIREBASE_CONFIG;
  if (!firebaseConfig || typeof firebaseConfig !== "object") {
    setStatus(
      "Missing Firebase config. Add window.MSPOT_ADMIN_FIREBASE_CONFIG in admin/firebase_config.local.js.",
      true
    );
    setLoginPending(true);
    return;
  }

  let allowlistedEmails;
  try {
    allowlistedEmails = await loadAllowlist();
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    setStatus(message, true);
    setLoginPending(true);
    return;
  }

  if (allowlistedEmails.size === 0) {
    setStatus("Allowlist is empty. Add at least one admin email.", true);
    setLoginPending(true);
    return;
  }

  if (typeof firebaseConfig.projectId !== "string" || !firebaseConfig.projectId) {
    setStatus("Firebase config must include projectId.", true);
    setLoginPending(true);
    return;
  }

  functionsBaseUrl = resolveFunctionsBaseUrl(firebaseConfig.projectId);

  const app = initializeApp(firebaseConfig);
  const auth = getAuth(app);

  loginForm.addEventListener("submit", async (event) => {
    event.preventDefault();

    const email = normalizeEmail(emailInput.value);
    const password = passwordInput.value;
    if (!email || !password) {
      setStatus("Enter both email and password.", true);
      return;
    }

    setLoginPending(true);
    setStatus("Signing in...");

    try {
      await signInWithEmailAndPassword(auth, email, password);
      passwordInput.value = "";
    } catch (_error) {
      setStatus("Sign-in failed. Verify credentials and enabled auth provider.", true);
    } finally {
      setLoginPending(false);
    }
  });

  signoutButton.addEventListener("click", async () => {
    await signOut(auth);
    setStatus("Signed out.");
  });

  queueRefreshButton.addEventListener("click", () => {
    void loadPendingQueue();
  });

  approveButton.addEventListener("click", () => {
    void moderateSelectedSpot("approve");
  });

  rejectButton.addEventListener("click", () => {
    void moderateSelectedSpot("reject");
  });

  removeButton.addEventListener("click", () => {
    void moderateSelectedSpot("remove");
  });

  onAuthStateChanged(auth, async (user) => {
    if (!user) {
      if (hadActiveAdminSession) {
        setStatus("Session expired. Please sign in again.", true);
      }

      hadActiveAdminSession = false;
      activeAdminEmail = "";
      showSignedOutState();
      return;
    }

    const email = typeof user.email === "string" ? normalizeEmail(user.email) : "";
    if (!email || !allowlistedEmails.has(email)) {
      setStatus("Access denied: this account is not on the admin allowlist.", true);
      await signOut(auth);
      return;
    }

    activeAdminEmail = email;
    hadActiveAdminSession = true;
    showAuthorizedState(email);
    await Promise.all([loadPendingQueue(), loadModerationAudit()]);
  });
}

void bootstrap();
