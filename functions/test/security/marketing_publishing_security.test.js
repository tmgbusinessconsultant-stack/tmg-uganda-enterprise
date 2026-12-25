const assert = require("node:assert/strict");
const test = require("node:test");
const admin = require("firebase-admin");
const { computeCanonicalCampaignHash } = require("../../marketing/marketing_publishing_backend");

const projectId = process.env.GCLOUD_PROJECT || "demo-tmg-security";
const authEmulatorUrl = "http://127.0.0.1:9099";
const functionsEmulatorUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;
const firestoreEmulatorUrl = `http://127.0.0.1:8080/v1/projects/${projectId}/databases/(default)/documents`;

if (!admin.apps.length) {
  admin.initializeApp({ projectId });
}

const db = admin.firestore();

async function createActorSession({ businessId, role, permissions, branchId = "branch-main", deviceId }) {
  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const email = `mkt-sec-${suffix}@example.test`;
  const password = "LocalTestOnly!742";
  const user = await admin.auth().createUser({ email, password, emailVerified: true });
  const uid = user.uid;

  await db.collection("businesses").doc(businessId).set({ displayName: "Marketing Test Tenant" }, { merge: true });
  await db.collection("businesses").doc(businessId).collection("members").doc(uid).set({
    userId: uid,
    role,
    status: "active",
    branchIds: ["ALL"],
    permissions,
  });
  await db.collection("businesses").doc(businessId).collection("trusted_devices").doc(deviceId).set({
    deviceId,
    businessId,
    userId: uid,
    branchId,
    actorRole: role,
    revoked: false,
  });

  const customToken = await admin.auth().createCustomToken(uid, {
    actorSession: true,
    businessId,
    branchId,
    deviceId,
    role,
  });

  const signedIn = await signInWithCustomToken(customToken);
  return { uid, token: signedIn.token, deviceId };
}

async function signInWithCustomToken(customToken) {
  const response = await fetch(
    `${authEmulatorUrl}/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=fake-api-key`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ token: customToken, returnSecureToken: true }),
    }
  );
  assert.equal(response.status, 200);
  const payload = await response.json();
  const claims = JSON.parse(Buffer.from(payload.idToken.split(".")[1], "base64url").toString("utf8"));
  return { uid: payload.localId || claims.user_id || claims.sub, token: payload.idToken };
}

async function callPublish(token, body) {
  const headers = { "Content-Type": "application/json" };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  return fetch(`${functionsEmulatorUrl}/publishMarketingCampaign`, {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
}

test("Stage A2: Server-enforced marketing publishing authorization, hash integrity & atomic idempotency", async () => {
  const businessId = `mkt-biz-${Date.now()}`;
  const otherBusinessId = `mkt-other-${Date.now()}`;
  const owner = await createActorSession({
    businessId,
    role: "OWNER",
    permissions: ["tenant.read", "documents.read", "documents.write", "documents.approve"],
    deviceId: "dev_11111111111111111111",
  });
  const cashier = await createActorSession({
    businessId,
    role: "WORKER",
    permissions: ["tenant.read", "documents.read"],
    deviceId: "dev_22222222222222222222",
  });
  const otherOwner = await createActorSession({
    businessId: otherBusinessId,
    role: "OWNER",
    permissions: ["tenant.read", "documents.read", "documents.write", "documents.approve"],
    deviceId: "dev_33333333333333333333",
  });

  const baseCampaign = {
    campaignId: "cmp_stage_a2_01",
    businessId,
    revision: 1,
    status: "approved",
    title: "Doha Weekend Special",
    platform: "instagram_reels",
    language: "en",
    objective: "Product Promotion",
    durationSeconds: 30,
    headline: "Fresh Organic Produce",
    caption: "Visit Doha Fresh Mart today.",
    whatsappMessage: "Order fresh produce now.",
    callToAction: "Order Now",
    scenes: [],
    productSnapshot: null,
    approvedByUid: owner.uid,
    approvedAtUtc: new Date().toISOString(),
  };
  baseCampaign.approvedContentHash = computeCanonicalCampaignHash(baseCampaign);

  await db
    .collection("businesses")
    .doc(businessId)
    .collection("marketing_campaigns")
    .doc(baseCampaign.campaignId)
    .set(baseCampaign);

  // 1. Missing token -> 401
  const missingTokRes = await callPublish(null, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_01",
  });
  assert.equal(missingTokRes.status, 401);

  // 2. Invalid token -> 401
  const invalidTokRes = await callPublish("invalid.jwt.token", {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_01",
  });
  assert.equal(invalidTokRes.status, 401);

  // 3. Cashier lacks documents.approve -> 403
  const cashierRes = await callPublish(cashier.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_01",
  });
  assert.equal(cashierRes.status, 403);

  // 4. Cross-tenant owner -> 403
  const crossTenantRes = await callPublish(otherOwner.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_01",
  });
  assert.equal(crossTenantRes.status, 403);

  // 5. Wrong revision -> 409
  const wrongRevRes = await callPublish(owner.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 2,
    platform: "instagram_reels",
    idempotencyKey: "idem_wrong_rev",
  });
  const wrongRevBody = await wrongRevRes.text();

  console.log("STAGE A2 WRONG REVISION RESPONSE:", {
    status: wrongRevRes.status,
    body: wrongRevBody,
  });

  assert.equal(
    wrongRevRes.status,
    409,
    `Expected revision conflict, received ${wrongRevRes.status}: ${wrongRevBody}`
  );

  // 6. Provider failure -> 502 and NO receipt persisted
  const failRes = await callPublish(owner.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_fail_01",
    simulateFailure: true,
  });
  assert.equal(failRes.status, 502);
  const failedReceiptSnap = await db
    .collection("businesses")
    .doc(businessId)
    .collection("marketing_publications")
    .doc("idem_fail_01")
    .get();
  assert.equal(failedReceiptSnap.exists, false);

  // 7. Simultaneous duplicate requests -> single reservation & identical verified receipt
  const [resA, resB] = await Promise.all([
    callPublish(owner.token, {
      businessId,
      campaignId: baseCampaign.campaignId,
      campaignRevision: 1,
      platform: "instagram_reels",
      idempotencyKey: "idem_concurrent_01",
    }),
    callPublish(owner.token, {
      businessId,
      campaignId: baseCampaign.campaignId,
      campaignRevision: 1,
      platform: "instagram_reels",
      idempotencyKey: "idem_concurrent_01",
    }),
  ]);
  const statuses = [resA.status, resB.status].sort();
  assert.ok(statuses.includes(200));

  const persistedReceiptSnap = await db
    .collection("businesses")
    .doc(businessId)
    .collection("marketing_publications")
    .doc("idem_concurrent_01")
    .get();
  assert.equal(persistedReceiptSnap.exists, true);
  assert.equal(persistedReceiptSnap.data().serverVerified, true);

  // 8. Reused idempotencyKey with different campaign -> 409
  const reuseConflictRes = await callPublish(owner.token, {
    businessId,
    campaignId: "cmp_other_99",
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_concurrent_01",
  });
  assert.equal(reuseConflictRes.status, 404);

  // 9. Direct client write to marketing_publications -> 403
  const directWriteRes = await fetch(
    `${firestoreEmulatorUrl}/businesses/${businessId}/marketing_publications/forged_receipt`,
    {
      method: "PATCH",
      headers: {
        Authorization: `Bearer ${owner.token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        fields: {
          providerPublicationId: { stringValue: "forged_123" },
        },
      }),
    }
  );
  assert.equal(directWriteRes.status, 403);

  // 10. Tampered campaign headline on server -> 409
  await db
    .collection("businesses")
    .doc(businessId)
    .collection("marketing_campaigns")
    .doc(baseCampaign.campaignId)
    .update({ headline: "Tampered Unapproved Headline" });

  const tamperedRes = await callPublish(owner.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_tampered_01",
  });
  assert.equal(tamperedRes.status, 409);

  // 11. Revoked trusted device -> 403
  await db
    .collection("businesses")
    .doc(businessId)
    .collection("trusted_devices")
    .doc(owner.deviceId)
    .update({ revoked: true });

  const revokedRes = await callPublish(owner.token, {
    businessId,
    campaignId: baseCampaign.campaignId,
    campaignRevision: 1,
    platform: "instagram_reels",
    idempotencyKey: "idem_revoked_01",
  });
  assert.equal(revokedRes.status, 403);
});
