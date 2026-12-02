const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const test = require("node:test");
const admin = require("firebase-admin");

const projectId = process.env.GCLOUD_PROJECT || "demo-tmg-security";
const authEmulatorUrl = "http://127.0.0.1:9099";
const functionsEmulatorUrl = `http://127.0.0.1:5001/${projectId}/us-central1`;
const firestoreEmulatorUrl = `http://127.0.0.1:8080/v1/projects/${projectId}/databases/(default)/documents`;

if (!admin.apps.length) {
  admin.initializeApp({ projectId });
}

const db = admin.firestore();

async function createUser({ emailVerified = true } = {}) {
  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const email = `security-${suffix}@example.test`;
  const password = "LocalTestOnly!742";
  const user = await admin.auth().createUser({ email, password, emailVerified });
  const response = await fetch(
    `${authEmulatorUrl}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    }
  );
  assert.equal(response.status, 200);
  const payload = await response.json();
  return { uid: user.uid, token: payload.idToken, email, password };
}

async function refreshIdToken(user) {
  const response = await fetch(
    `${authEmulatorUrl}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        email: user.email,
        password: user.password,
        returnSecureToken: true,
      }),
    }
  );
  assert.equal(response.status, 200);
  return (await response.json()).idToken;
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

function hashPin(pin, salt, iterations = 1000) {
  return crypto
    .pbkdf2Sync(Buffer.from(pin, "utf8"), Buffer.from(salt, "utf8"), iterations, 32, "sha256")
    .toString("hex");
}

async function callFunction(name, token, body, method = "POST") {
  return fetch(`${functionsEmulatorUrl}/${name}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
}

async function firestoreRequest(path, token, method = "GET", body) {
  return fetch(`${firestoreEmulatorUrl}/${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
}

async function firestoreQuery(path, collectionId, token, where) {
  return fetch(`${firestoreEmulatorUrl}/${path}:runQuery`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId }],
        ...(where === undefined ? {} : { where }),
      },
    }),
  });
}

test("tenant authorization requires server-managed membership and enforces branch scope", async (t) => {
  const member = await createUser();
  const stranger = await createUser();
  const businessId = `security-${member.uid}`;
  const otherBusinessId = `other-${member.uid}`;
  const memberDeviceId = "dev_aaaaaaaaaaaaaaaaaaaa";
  const ownerDeviceId = "dev_dddddddddddddddddddd";
  const ownerCloudToken = member.token;
  const tenantRef = db.collection("businesses").doc(businessId);
  let forgedClaimsToken = stranger.token;
  let ownerActor;
  let workerActor;

  await tenantRef.set({ displayName: "Emulator tenant", ownerUid: member.uid });
  await tenantRef.collection("members").doc(member.uid).set({
    userId: member.uid,
    role: "OWNER",
    status: "active",
    branchIds: ["ALL"],
    permissions: [
      "tenant.read",
      "tenant.update",
      "tenant.members.read",
      "workforce.read",
      "workforce.manage",
      "sales.read",
      "sales.write",
      "inventory.read",
      "inventory.write",
      "crm.read",
      "crm.write",
      "finance.read",
      "finance.write",
      "finance.manage",
      "analytics.read",
      "audit.read",
      "security.devices.read",
      "security.devices.manage",
    ],
  });
  await tenantRef.collection("pos_receipts").doc("receipt-a").set({
    branchId: "branch-a",
    createdAt: "2026-01-02T00:00:00.000Z",
    total: 10,
  });
  await tenantRef.collection("pos_receipts").doc("receipt-b").set({
    branchId: "branch-b",
    createdAt: "2026-01-01T00:00:00.000Z",
    total: 20,
  });
  await tenantRef.collection("branches").doc("branch-a").set({
    branchId: "branch-a",
    name: "Branch A",
  });
  await tenantRef.collection("branches").doc("branch-b").set({
    branchId: "branch-b",
    name: "Branch B",
  });
  await tenantRef.collection("catalog_items").doc("global-item").set({
    branchId: "ALL",
    name: "Shared catalog item",
  });
  await tenantRef.collection("catalog_items").doc("other-branch-item").set({
    branchId: "branch-b",
    name: "Branch B item",
  });
  await db.collection("businesses").doc(otherBusinessId).set({ displayName: "Other tenant" });
  await db.collection("users").doc(member.uid).set({ displayName: "Emulator user" });

  t.after(async () => {
    await admin.auth().deleteUser(member.uid);
    await admin.auth().deleteUser(stranger.uid);
    if (ownerActor?.uid) await admin.auth().deleteUser(ownerActor.uid);
    if (workerActor?.uid) await admin.auth().deleteUser(workerActor.uid);
  });

  await t.test("rejects client-supplied role authority", async () => {
    const response = await callFunction("issueTenantSession", member.token, {
      businessId,
      role: "ADMIN",
    });
    assert.equal(response.status, 400);
  });

  await t.test("rejects invalid authentication tokens", async () => {
    const response = await callFunction("issueTenantSession", "invalid-token", {
      businessId,
    });
    assert.equal(response.status, 401);
  });

  await t.test("issues cloud authority only after verifying the selected local actor PIN", async () => {
    const ownerLogin = await callFunction("issueTenantSession", ownerCloudToken, {
      businessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId: ownerDeviceId,
    });
    assert.equal(ownerLogin.status, 200);
    const ownerLoginPayload = await ownerLogin.json();
    ownerActor = await signInWithCustomToken(ownerLoginPayload.customToken);
    const ownerClaims = await admin.auth().verifyIdToken(ownerActor.token);
    assert.equal(ownerClaims.actorSession, true);
    assert.equal(ownerClaims.businessId, businessId);
    assert.equal(ownerClaims.role, "OWNER");

    const actorSync = await callFunction("syncTenantActors", ownerActor.token, {
      businessId,
      actors: [{
        actorId: "worker-a",
        branchId: "branch-a",
        displayName: "Emulator Worker",
        role: "WORKER",
        pinHash: hashPin("2468", "emulator-worker-salt"),
        pinSalt: "emulator-worker-salt",
        pinIterations: 1000,
      }],
    });
    assert.equal(actorSync.status, 200);
    assert.equal((await actorSync.json()).actorCount, 1);
    const rootCannotProvisionStaff = await callFunction(
      "syncTenantActors",
      ownerCloudToken,
      {
        businessId,
        actors: [{
          actorId: "forged-manager",
          branchId: "branch-a",
          displayName: "Forged",
          role: "MANAGER",
          pinHash: hashPin("9876", "forged-salt"),
          pinSalt: "forged-salt",
          pinIterations: 1000,
        }],
      }
    );
    assert.equal(rootCannotProvisionStaff.status, 403);

    const workerLogin = await callFunction("issueTenantSession", ownerActor.token, {
      businessId,
      actorId: "worker-a",
      actorPin: "2468",
      branchId: "branch-a",
      deviceId: ownerDeviceId,
    });
    assert.equal(workerLogin.status, 200);
    workerActor = await signInWithCustomToken((await workerLogin.json()).customToken);
    const workerClaims = await admin.auth().verifyIdToken(workerActor.token);
    assert.equal(workerClaims.actorSession, true);
    assert.equal(workerClaims.role, "WORKER");
    assert.equal(workerClaims.branchId, "branch-a");
    assert.notEqual(workerActor.uid, member.uid);
    await db.collection("users").doc(workerActor.uid).set({
      displayName: "Emulator Worker",
    });

    const deniedBranch = await callFunction("issueTenantSession", workerActor.token, {
      businessId,
      actorId: "worker-a",
      actorPin: "2468",
      branchId: "branch-b",
      deviceId: ownerDeviceId,
    });
    assert.equal(deniedBranch.status, 403);

    const retainedOwnerAttempt = await callFunction("issueTenantSession", ownerCloudToken, {
      businessId,
      actorId: "owner",
      actorPin: "9999",
      branchId: "ALL",
      deviceId: "dev_eeeeeeeeeeeeeeeeeeee",
    });
    assert.equal(retainedOwnerAttempt.status, 403);
    member.token = workerActor.token;
  });

  await t.test("requires a registered device and denies client-managed revocation", async () => {
    const roleMismatch = await callFunction("registerTenantDevice", member.token, {
      businessId,
      deviceId: "dev_bbbbbbbbbbbbbbbbbbbb",
      branchId: "branch-a",
      platform: "Test",
      actorRole: "BOSS",
    });
    assert.equal(roleMismatch.status, 403);

    const missingDevice = await callFunction("issueTenantSession", ownerCloudToken, {
      businessId,
      actorId: "worker-a",
      actorPin: "2468",
      branchId: "branch-a",
      deviceId: "dev_bbbbbbbbbbbbbbbbbbbb",
    });
    assert.equal(missingDevice.status, 403);

    const unauthorizedRevoke = await callFunction("revokeTenantDevice", member.token, {
      businessId,
      targetDeviceId: ownerDeviceId,
    });
    assert.equal(unauthorizedRevoke.status, 403);

    const clientRevocation = await firestoreRequest(
      `businesses/${businessId}/trusted_devices/${ownerDeviceId}`,
      member.token,
      "PATCH",
      {
        fields: {
          revoked: { booleanValue: true },
        },
      }
    );
    assert.equal(clientRevocation.status, 403);
  });

  await t.test("rejects missing membership and platform-role claims as tenant authority", async () => {
    const missingMembership = await callFunction("issueTenantSession", stranger.token, {
      businessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId: "dev_ffffffffffffffffffff",
    });
    assert.equal(missingMembership.status, 403);

    await admin.auth().setCustomUserClaims(stranger.uid, {
      businessId,
      role: "ADMIN",
      admin: true,
    });
    forgedClaimsToken = await refreshIdToken(stranger);
    const forgedTenant = await callFunction("getPaginatedBusinessReceipts", forgedClaimsToken, {
      businessId,
    });
    assert.equal(forgedTenant.status, 403);

    await db.collection("businesses").doc(otherBusinessId).collection("members").doc(stranger.uid).set({
      userId: stranger.uid,
      role: "ADMIN",
      status: "active",
      branchIds: ["ALL"],
      permissions: ["tenant.read", "sales.read"],
    });
    const platformRoleAsTenant = await callFunction("issueTenantSession", forgedClaimsToken, {
      businessId: otherBusinessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId: "dev_ffffffffffffffffffff",
    });
    assert.equal(platformRoleAsTenant.status, 403);
  });

  await t.test("receipt endpoint requires tenant membership and returns only authorized branch data", async () => {
    const response = await callFunction("getPaginatedBusinessReceipts", member.token, {
      businessId,
      branchId: "branch-a",
    });
    assert.equal(response.status, 200);
    const payload = await response.json();
    assert.equal(payload.branchId, "branch-a");
    assert.deepEqual(payload.items.map((item) => item.id), ["receipt-a"]);

    const crossTenant = await callFunction("getPaginatedBusinessReceipts", member.token, {
      businessId: otherBusinessId,
    });
    assert.equal(crossTenant.status, 403);

    const otherSessionBranch = await callFunction(
      "getPaginatedBusinessReceipts",
      member.token,
      { businessId, branchId: "branch-b" }
    );
    assert.equal(otherSessionBranch.status, 403);
  });

  await t.test("Firestore rules deny cross-tenant access and client membership escalation", async () => {
    const retainedOwnerRead = await firestoreRequest(
      `businesses/${businessId}`,
      ownerCloudToken
    );
    assert.equal(retainedOwnerRead.status, 403);

    const ownTenant = await firestoreRequest(`businesses/${businessId}`, member.token);
    assert.equal(ownTenant.status, 200);

    const otherTenant = await firestoreRequest(`businesses/${otherBusinessId}`, member.token);
    assert.equal(otherTenant.status, 403);

    const adminClaimTenantRead = await firestoreRequest(`businesses/${businessId}`, forgedClaimsToken);
    assert.equal(adminClaimTenantRead.status, 403);

    const membershipWrite = await firestoreRequest(
      `businesses/${businessId}/members/${member.uid}`,
      member.token,
      "PATCH",
      {
        fields: {
          userId: { stringValue: member.uid },
          role: { stringValue: "OWNER" },
          status: { stringValue: "active" },
          branchIds: { arrayValue: { values: [{ stringValue: "ALL" }] } },
          permissions: { arrayValue: { values: [{ stringValue: "tenant.manage" }] } },
        },
      }
    );
    assert.equal(membershipWrite.status, 403);

    const deviceWrite = await firestoreRequest(
      `businesses/${businessId}/trusted_devices/${ownerDeviceId}`,
      member.token,
      "PATCH",
      {
        fields: {
          revoked: { booleanValue: false },
        },
      }
    );
    assert.equal(deviceWrite.status, 403);

    const selfRoleChange = await firestoreRequest(
      `users/${workerActor.uid}`,
      member.token,
      "PATCH",
      {
        fields: {
          displayName: { stringValue: "Emulator user" },
          role: { stringValue: "ADMIN" },
        },
      }
    );
    assert.equal(selfRoleChange.status, 403);

    const workerCannotUpdateTenant = await firestoreRequest(
      `businesses/${businessId}`,
      member.token,
      "PATCH",
      { fields: { displayName: { stringValue: "Updated tenant label" } } }
    );
    assert.equal(workerCannotUpdateTenant.status, 403);
    const staleOwnerUpdate = await firestoreRequest(
      `businesses/${businessId}`,
      ownerActor.token,
      "PATCH",
      { fields: { displayName: { stringValue: "Stale owner attempt" } } }
    );
    assert.equal(staleOwnerUpdate.status, 403);

    const ownerReauth = await callFunction("issueTenantSession", member.token, {
      businessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId: ownerDeviceId,
    });
    assert.equal(ownerReauth.status, 200);
    const activeOwnerActor = await signInWithCustomToken((await ownerReauth.json()).customToken);

    const safeTenantUpdate = await firestoreRequest(
      `businesses/${businessId}?updateMask.fieldPaths=displayName`,
      activeOwnerActor.token,
      "PATCH",
      { fields: { displayName: { stringValue: "Updated tenant label" } } }
    );
    assert.equal(safeTenantUpdate.status, 200);

    const ownerUidChange = await firestoreRequest(
      `businesses/${businessId}`,
      activeOwnerActor.token,
      "PATCH",
      { fields: { ownerUid: { stringValue: stranger.uid } } }
    );
    assert.equal(ownerUidChange.status, 403);

    const workerReauth = await callFunction("issueTenantSession", ownerCloudToken, {
      businessId,
      actorId: "worker-a",
      actorPin: "2468",
      branchId: "branch-a",
      deviceId: ownerDeviceId,
    });
    assert.equal(workerReauth.status, 200);
    member.token = (await signInWithCustomToken((await workerReauth.json()).customToken)).token;

    const unprovisionedTenant = await firestoreRequest(
      `businesses?documentId=client-created-${member.uid}`,
      member.token,
      "POST",
      { fields: { ownerUid: { stringValue: member.uid } } }
    );
    assert.equal(unprovisionedTenant.status, 403);

    const selfPlatformAdmin = await firestoreRequest(
      `tmg_platform_admins/${member.uid}`,
      member.token,
      "PATCH",
      { fields: { status: { stringValue: "active" } } }
    );
    assert.equal(selfPlatformAdmin.status, 403);

    const branchRead = await firestoreRequest(
      `businesses/${businessId}/pos_receipts/receipt-a`,
      member.token
    );
    assert.equal(branchRead.status, 200);

    const otherSessionBranchRead = await firestoreRequest(
      `businesses/${businessId}/pos_receipts/receipt-b`,
      member.token
    );
    assert.equal(otherSessionBranchRead.status, 403);

    const branchWrite = await firestoreRequest(
      `businesses/${businessId}/pos_receipts?documentId=receipt-c`,
      member.token,
      "POST",
      {
        fields: {
          branchId: { stringValue: "branch-a" },
          createdAt: { stringValue: "2026-01-03T00:00:00.000Z" },
          total: { integerValue: "30" },
        },
      }
    );
    assert.equal(branchWrite.status, 200);

    const otherBranchWrite = await firestoreRequest(
      `businesses/${businessId}/pos_receipts/receipt-b`,
      member.token,
      "PATCH",
      {
        fields: {
          branchId: { stringValue: "branch-b" },
          createdAt: { stringValue: "2026-01-04T00:00:00.000Z" },
          total: { integerValue: "40" },
        },
      }
    );
    assert.equal(otherBranchWrite.status, 403);

    const ungrantedInventoryRead = await firestoreRequest(
      `businesses/${businessId}/catalog_items/item-a`,
      member.token
    );
    assert.equal(ungrantedInventoryRead.status, 403);

    const ungrantedFinanceRead = await firestoreRequest(
      `businesses/${businessId}/financial_periods/period-a`,
      member.token
    );
    assert.equal(ungrantedFinanceRead.status, 403);

    const filteredReceipts = await firestoreQuery(
      `businesses/${businessId}`,
      "pos_receipts",
      member.token,
      {
        fieldFilter: {
          field: { fieldPath: "branchId" },
          op: "EQUAL",
          value: { stringValue: "branch-a" },
        },
      }
    );
    assert.equal(filteredReceipts.status, 200);
    const receiptResults = await filteredReceipts.json();
    assert.deepEqual(
      receiptResults
          .filter((result) => result.document)
          .map((result) => result.document.name.split("/").pop())
          .sort(),
      ["receipt-a", "receipt-c"]
    );

    const unfilteredReceipts = await firestoreQuery(
      `businesses/${businessId}`,
      "pos_receipts",
      member.token
    );
    assert.equal(unfilteredReceipts.status, 403);

    const filteredBranches = await firestoreQuery(
      `businesses/${businessId}`,
      "branches",
      member.token,
      {
        fieldFilter: {
          field: { fieldPath: "branchId" },
          op: "EQUAL",
          value: { stringValue: "branch-a" },
        },
      }
    );
    assert.equal(filteredBranches.status, 200);
    const branchResults = await filteredBranches.json();
    assert.equal(branchResults.length, 1);
    assert.match(branchResults[0].document.name, /branch-a$/);

    const globalCatalogItem = await firestoreRequest(
      `businesses/${businessId}/catalog_items/global-item`,
      member.token
    );
    assert.equal(globalCatalogItem.status, 200);

    const crossBranchCatalogItem = await firestoreRequest(
      `businesses/${businessId}/catalog_items/other-branch-item`,
      member.token
    );
    assert.equal(crossBranchCatalogItem.status, 403);
  });

  await t.test("rate-limits repeated invalid actor PIN attempts", async () => {
    let lastStatus = 0;
    for (let attempt = 0; attempt < 5; attempt++) {
      const badAttempt = await callFunction("issueTenantSession", ownerCloudToken, {
        businessId,
        actorId: "worker-a",
        actorPin: "0000",
        branchId: "branch-a",
        deviceId: ownerDeviceId,
      });
      lastStatus = badAttempt.status;
    }
    assert.equal(lastStatus, 429);

    const lockedOutValidPin = await callFunction("issueTenantSession", ownerCloudToken, {
      businessId,
      actorId: "worker-a",
      actorPin: "2468",
      branchId: "branch-a",
      deviceId: ownerDeviceId,
    });
    assert.equal(lockedOutValidPin.status, 429);
  });
});

test("verified email identity provisions a new owner membership server-side", async (t) => {
  const owner = await createUser({ emailVerified: true });
  const unverified = await createUser({ emailVerified: false });
  const businessId = `provisioned-${owner.uid}`;
  const unverifiedBusinessId = `unverified-${unverified.uid}`;
  const orphanBusinessId = `orphan-${owner.uid}`;
  const deepOrphanBusinessId = `deep-orphan-${owner.uid}`;
  const ownerDeviceId = "dev_cccccccccccccccccccc";

  t.after(async () => {
    await admin.auth().deleteUser(owner.uid);
    await admin.auth().deleteUser(unverified.uid);
  });

  const unverifiedResponse = await callFunction(
    "provisionTenantOwner",
    unverified.token,
    { businessId: unverifiedBusinessId, displayName: "Unverified" }
  );
  assert.equal(unverifiedResponse.status, 403);
  assert.equal(
    (await db.collection("businesses").doc(unverifiedBusinessId).get()).exists,
    false
  );

  await db
    .collection("businesses")
    .doc(orphanBusinessId)
    .collection("pos_receipts")
    .doc("legacy-receipt")
    .set({ branchId: "branch-a", total: 10 });
  const orphanProvisioning = await callFunction(
    "provisionTenantOwner",
    owner.token,
    { businessId: orphanBusinessId, displayName: "Orphan Claim Attempt" }
  );
  assert.equal(orphanProvisioning.status, 409);
  assert.equal(
    (await db.collection("businesses").doc(orphanBusinessId).get()).exists,
    false
  );

  await db
    .collection("businesses")
    .doc(deepOrphanBusinessId)
    .collection("branches")
    .doc("missing-branch")
    .collection("pos_receipts")
    .doc("deep-orphan-receipt")
    .set({ branchId: "branch-a", total: 15 });
  const deepOrphanProvisioning = await callFunction(
    "provisionTenantOwner",
    owner.token,
    { businessId: deepOrphanBusinessId, displayName: "Deep Orphan Claim Attempt" }
  );
  assert.equal(deepOrphanProvisioning.status, 409);

  await db.collection("businesses").doc(unverifiedBusinessId).set({ displayName: "Legacy" });
  await db
    .collection("businesses")
    .doc(unverifiedBusinessId)
    .collection("members")
    .doc(unverified.uid)
    .set({
      userId: unverified.uid,
      role: "OWNER",
      status: "active",
      branchIds: ["ALL"],
      permissions: ["tenant.read", "sales.read"],
    });
  const unverifiedSession = await callFunction(
    "issueTenantSession",
    unverified.token,
    {
      businessId: unverifiedBusinessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId: ownerDeviceId,
    }
  );
  assert.equal(unverifiedSession.status, 403);
  const unverifiedFirestoreRead = await firestoreRequest(
    `businesses/${unverifiedBusinessId}`,
    unverified.token
  );
  assert.equal(unverifiedFirestoreRead.status, 403);

  const forgedAuthority = await callFunction(
    "provisionTenantOwner",
    owner.token,
    {
      businessId,
      displayName: "Verified Owner",
      role: "ADMIN",
      permissions: ["tenant.manage"],
      ownerUid: unverified.uid,
    }
  );
  assert.equal(forgedAuthority.status, 400);

  const provisioned = await callFunction("provisionTenantOwner", owner.token, {
    businessId,
    displayName: "Verified Owner",
    phone: "+0000000000",
  });
  assert.equal(provisioned.status, 201);

  const tenant = await db.collection("businesses").doc(businessId).get();
  const membership = await db
    .collection("businesses")
    .doc(businessId)
    .collection("members")
    .doc(owner.uid)
    .get();
  assert.equal(tenant.get("ownerUid"), owner.uid);
  assert.equal(membership.get("userId"), owner.uid);
  assert.equal(membership.get("role"), "OWNER");
  assert.equal(membership.get("status"), "active");
  assert.deepEqual(membership.get("branchIds"), ["ALL"]);
  assert.ok(membership.get("permissions").includes("tenant.read"));
  assert.ok(membership.get("permissions").includes("finance.manage"));

  const forgedDevice = await callFunction("registerTenantDevice", owner.token, {
    businessId,
    deviceId: ownerDeviceId,
    branchId: "ALL",
    platform: "Test",
    role: "ADMIN",
  });
  assert.equal(forgedDevice.status, 403);
  const registration = await callFunction("registerTenantDevice", owner.token, {
    businessId,
    deviceId: ownerDeviceId,
    branchId: "ALL",
    platform: "Test",
    actorRole: "BOSS",
  });
  assert.equal(registration.status, 403);
  const session = await callFunction("issueTenantSession", owner.token, {
    businessId,
    actorId: "owner",
    actorPin: "1234",
    branchId: "ALL",
    deviceId: ownerDeviceId,
  });
  assert.equal(session.status, 200);
  const ownerActor = await signInWithCustomToken((await session.json()).customToken);
  t.after(async () => {
    await admin.auth().deleteUser(ownerActor.uid);
  });
  const deviceRecord = await db
    .collection("businesses")
    .doc(businessId)
    .collection("trusted_devices")
    .doc(ownerDeviceId)
    .get();
  assert.equal(deviceRecord.get("userId"), ownerActor.uid);
  assert.equal(deviceRecord.get("actorRole"), "OWNER");
  assert.equal(deviceRecord.get("branchId"), "ALL");

  const revocation = await callFunction("revokeTenantDevice", ownerActor.token, {
    businessId,
    targetDeviceId: ownerDeviceId,
  });
  assert.equal(revocation.status, 200);
  const revokedDevice = await db
    .collection("businesses")
    .doc(businessId)
    .collection("trusted_devices")
    .doc(ownerDeviceId)
    .get();
  assert.equal(revokedDevice.get("revoked"), true);
  assert.equal(revokedDevice.get("revokedByUid"), ownerActor.uid);
  const auditEvents = await db
    .collection("businesses")
    .doc(businessId)
    .collection("security_events")
    .where("eventType", "==", "DEVICE_REVOKED")
    .get();
  assert.equal(auditEvents.size, 1);
  const clientCannotRestore = await firestoreRequest(
    `businesses/${businessId}/trusted_devices/${ownerDeviceId}`,
    ownerActor.token,
    "PATCH",
    { fields: { revoked: { booleanValue: false } } }
  );
  assert.equal(clientCannotRestore.status, 403);
  const revokedSession = await callFunction("issueTenantSession", owner.token, {
    businessId,
    actorId: "owner",
    actorPin: "1234",
    branchId: "ALL",
    deviceId: ownerDeviceId,
  });
  assert.equal(revokedSession.status, 409);

  const existingTenant = await callFunction("provisionTenantOwner", owner.token, {
    businessId,
    displayName: "Attempted takeover",
  });
  assert.equal(existingTenant.status, 409);
  const conflictPayload = await existingTenant.json();
  assert.match(conflictPayload.error, /reviewed recovery/);
});

test("Phase 2: isolates tenant documents, shared templates, branch scopes, and read-only global templates", async (t) => {
  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2, 8)}`;
  const tenantA = `biz_doc_a_${suffix}`;
  const tenantB = `biz_doc_b_${suffix}`;
  const ownerA = await createUser();
  const ownerB = await createUser();
  t.after(async () => {
    await admin.auth().deleteUser(ownerA.uid);
    await admin.auth().deleteUser(ownerB.uid);
  });

  // Provision Tenant A and Tenant B owners
  assert.equal(
    (await callFunction("provisionTenantOwner", ownerA.token, {
      businessId: tenantA,
      displayName: "Tenant A Owner",
    })).status,
    201
  );
  assert.equal(
    (await callFunction("provisionTenantOwner", ownerB.token, {
      businessId: tenantB,
      displayName: "Tenant B Owner",
    })).status,
    201
  );

  // Issue owner actor sessions (bootstraps owner actor & registers trusted devices)
  const devA = `dev_${crypto.randomBytes(10).toString("hex")}`;
  const devB = `dev_${crypto.randomBytes(10).toString("hex")}`;

  const sessA = await callFunction("issueTenantSession", ownerA.token, {
    businessId: tenantA,
    actorId: "owner",
    actorPin: "1234",
    branchId: "ALL",
    deviceId: devA,
  });
  assert.equal(sessA.status, 200);
  const actorA = await signInWithCustomToken((await sessA.json()).customToken);

  const sessB = await callFunction("issueTenantSession", ownerB.token, {
    businessId: tenantB,
    actorId: "owner",
    actorPin: "1234",
    branchId: "ALL",
    deviceId: devB,
  });
  assert.equal(sessB.status, 200);
  const actorB = await signInWithCustomToken((await sessB.json()).customToken);

  // 1. Legacy top-level /enterprise_documents is completely denied
  const topLevelWrite = await firestoreRequest(
    `enterprise_documents/doc_legacy_${suffix}`,
    actorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        title: { stringValue: "Legacy top-level doc" },
      },
    }
  );
  assert.equal(topLevelWrite.status, 403);

  // 2. Tenant A owner creates branch-scoped documents and a tenant shared template
  const docBr1Create = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br1_${suffix}`,
    actorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        branchId: { stringValue: "br_1" },
        title: { stringValue: "Branch 1 SOP" },
        documentStatus: { stringValue: "approved" },
      },
    }
  );
  assert.equal(docBr1Create.status, 200);

  const docBr2Create = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br2_${suffix}`,
    actorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        branchId: { stringValue: "br_2" },
        title: { stringValue: "Branch 2 Confidential Audit" },
        documentStatus: { stringValue: "approved" },
      },
    }
  );
  assert.equal(docBr2Create.status, 200);

  const sharedTplCreate = await firestoreRequest(
    `businesses/${tenantA}/shared_templates/tpl_a_${suffix}`,
    actorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        title: { stringValue: "Tenant A Custom Invoice Template" },
      },
    }
  );
  assert.equal(sharedTplCreate.status, 200);

  // 3. Cross-tenant isolation: Tenant B cannot read or write Tenant A documents or shared_templates
  const crossDocRead = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br1_${suffix}`,
    actorB.token,
    "GET"
  );
  assert.equal(crossDocRead.status, 403);

  const crossTplRead = await firestoreRequest(
    `businesses/${tenantA}/shared_templates/tpl_a_${suffix}`,
    actorB.token,
    "GET"
  );
  assert.equal(crossTplRead.status, 403);

  const crossDocWrite = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br1_${suffix}`,
    actorB.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        branchId: { stringValue: "br_1" },
        title: { stringValue: "Tampered by Tenant B" },
      },
    }
  );
  assert.equal(crossDocWrite.status, 403);

  // 4. Sync & switch device to branch-scoped WORKER on br_1 of Tenant A
  assert.equal(
    (await callFunction("syncTenantActors", actorA.token, {
      businessId: tenantA,
      actors: [
        {
          actorId: "worker_br1",
          role: "WORKER",
          branchId: "br_1",
          displayName: "Branch 1 Cashier",
          pinHash: hashPin("5678", "salt-worker-a"),
          pinSalt: "salt-worker-a",
          pinIterations: 1000,
        },
      ],
    })).status,
    200
  );

  const workerSess = await callFunction("issueTenantSession", actorA.token, {
    businessId: tenantA,
    actorId: "worker_br1",
    actorPin: "5678",
    branchId: "br_1",
    deviceId: devA,
  });
  assert.equal(workerSess.status, 200);
  const workerActorA = await signInWithCustomToken((await workerSess.json()).customToken);

  t.after(async () => {
    await admin.auth().deleteUser(actorA.uid);
    await admin.auth().deleteUser(actorB.uid);
    await admin.auth().deleteUser(workerActorA.uid);
  });

  // br_1 WORKER reads br_1 doc, denied br_2 doc, denied writes
  const workerReadBr1 = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br1_${suffix}`,
    workerActorA.token,
    "GET"
  );
  assert.equal(workerReadBr1.status, 200);

  const workerReadBr2 = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_br2_${suffix}`,
    workerActorA.token,
    "GET"
  );
  assert.equal(workerReadBr2.status, 403);

  const workerCreateDoc = await firestoreRequest(
    `businesses/${tenantA}/enterprise_documents/doc_worker_${suffix}`,
    workerActorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        branchId: { stringValue: "br_1" },
        title: { stringValue: "Unauthorized worker doc" },
      },
    }
  );
  assert.equal(workerCreateDoc.status, 403);

  const workerCreateTpl = await firestoreRequest(
    `businesses/${tenantA}/shared_templates/tpl_worker_${suffix}`,
    workerActorA.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: tenantA },
        title: { stringValue: "Unauthorized worker template" },
      },
    }
  );
  assert.equal(workerCreateTpl.status, 403);

  // 5. Global templates (/tmg_global_templates) are readable by signed-in users but never client-writable
  await db.collection("tmg_global_templates").doc(`global_tpl_${suffix}`).set({
    title: "Global Standard SOP",
    category: "Operations",
  });
  const globalRead = await firestoreRequest(
    `tmg_global_templates/global_tpl_${suffix}`,
    actorB.token,
    "GET"
  );
  assert.equal(globalRead.status, 200);

  const globalWrite = await firestoreRequest(
    `tmg_global_templates/global_tpl_${suffix}`,
    actorB.token,
    "PATCH",
    {
      fields: {
        title: { stringValue: "Poisoned global template" },
      },
    }
  );
  assert.equal(globalWrite.status, 403);
});