const { test } = require("node:test");
const assert = require("node:assert/strict");
const { createEstablishActorSessionHandler, createAiProxyHandler } = require("../server");

function makeMockRes() {
  return {
    statusCode: 200,
    body: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
}

function makeMockDb(seedDocs = {}) {
  const store = new Map(Object.entries(seedDocs));
  let txChain = Promise.resolve();
  function makeDocRef(docPath) {
    return {
      path: docPath,
      async get() {
        const val = store.get(docPath);
        return {
          exists: val !== undefined,
          data: () => (val ? { ...val } : undefined),
        };
      },
      async set(data) {
        store.set(docPath, { ...data });
      },
      async update(patch) {
        const cur = store.get(docPath) || {};
        store.set(docPath, { ...cur, ...patch });
      },
      collection(sub) {
        const prefix = `${docPath}/${sub}/`;
        return {
          doc(id) {
            return makeDocRef(`${prefix}${id}`);
          },
        };
      },
    };
  }
  return {
    store,
    collection(col) {
      return {
        doc(id) {
          return makeDocRef(`${col}/${id}`);
        },
      };
    },
    runTransaction(fn) {
      const next = txChain.then(() =>
        fn({
          get: (ref) => ref.get(),
          set: (ref, data) => ref.set(data),
          update: (ref, patch) => ref.update(patch),
        })
      );
      txChain = next.catch(() => {});
      return next;
    },
  };
}

test("Sprint 5H-P0-03: Rejects missing or invalid Firebase ID token with 401", async () => {
  const auth = {
    verifyIdToken: async () => {
      throw new Error("bad token");
    },
  };
  const handler = createEstablishActorSessionHandler(auth, makeMockDb());

  const resMissing = makeMockRes();
  await handler({ headers: {}, body: { businessId: "biz_1", deviceId: "dev_1" } }, resMissing);
  assert.equal(resMissing.statusCode, 401);

  const resInvalid = makeMockRes();
  await handler({ headers: { authorization: "Bearer bad" }, body: { businessId: "biz_1", deviceId: "dev_1" } }, resInvalid);
  assert.equal(resInvalid.statusCode, 401);
});

test("Sprint 5H-P0-03 (P0-A & P0-B): Atomic first-device bootstrap enrolls once, blocks concurrent/second device & requires explicit ownerUid", async () => {
  const auth = {
    verifyIdToken: async (tok) => ({ uid: tok }),
    createCustomToken: async (uid, claims) => `tok_${uid}_${claims.deviceId}`,
  };
  const db = makeMockDb({
    "businesses/biz_acme": { ownerUid: "uid_owner_1", bossName: "Acme Retail Group", lifecycleState: "active" },
    "businesses/biz_acme/members/uid_owner_1": {
      userId: "uid_owner_1",
      role: "BOSS",
      status: "active",
      permissions: ["documents.read", "documents.write", "documents.approve"],
      branchIds: ["ALL"],
    },
    "businesses/biz_no_owner": { bossName: "Missing Owner Tenant", lifecycleState: "active" },
    "businesses/biz_no_owner/members/uid_owner_1": {
      userId: "uid_owner_1",
      role: "BOSS",
      status: "active",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["ALL"],
    },
  });

  const handler = createEstablishActorSessionHandler(auth, db);

  // P0-B: Rejects tenant with missing explicit ownerUid
  const resNoOwner = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_owner_1" }, body: { businessId: "biz_no_owner", deviceId: "dev_1" } },
    resNoOwner
  );
  assert.equal(resNoOwner.statusCode, 403);

  // P0-A: Concurrent first-device attempts — only one succeeds and writes bootstrap lock
  const resA = makeMockRes();
  const resB = makeMockRes();
  await Promise.all([
    handler({ headers: { authorization: "Bearer uid_owner_1" }, body: { businessId: "biz_acme", deviceId: "dev_first" } }, resA),
    handler({ headers: { authorization: "Bearer uid_owner_1" }, body: { businessId: "biz_acme", deviceId: "dev_race_second" } }, resB),
  ]);
  const statuses = [resA.statusCode, resB.statusCode].sort();
  assert.deepEqual(statuses, [200, 403]);
  assert.equal(db.store.get("businesses/biz_acme/security_bootstrap/first_device").initialDeviceId, "dev_first");
});

test("Sprint 5H-P0-03 (P0-C & P0-D): Enforces exact branch binding & rejects revoked actor device on AI Proxy immediately", async () => {
  const auth = {
    verifyIdToken: async () => ({
      uid: "uid_staff",
      actorSession: true,
      businessId: "biz_acme",
      branchId: "branch_a",
      role: "STAFF",
      deviceId: "dev_staff_1",
    }),
    createCustomToken: async () => "custom_tok",
  };
  const db = makeMockDb({
    "businesses/biz_acme": { ownerUid: "uid_owner_1", lifecycleState: "active", aiConsentEnabled: true },
    "businesses/biz_acme/members/uid_staff": {
      userId: "uid_staff",
      role: "STAFF",
      status: "active",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["ALL"],
    },
    "businesses/biz_acme/trusted_devices/dev_staff_1": {
      userId: "uid_staff",
      businessId: "biz_acme",
      branchId: "branch_a",
      actorRole: "STAFF",
      revoked: false,
    },
  });

  const sessionHandler = createEstablishActorSessionHandler(auth, db);

  // P0-C: Even when member has branchIds: ['ALL'], requesting 'ALL' fails if trusted device is bound to 'branch_a'
  const resBranchMismatch = makeMockRes();
  await sessionHandler(
    { headers: { authorization: "Bearer tok" }, body: { businessId: "biz_acme", deviceId: "dev_staff_1" } },
    resBranchMismatch
  );
  assert.equal(resBranchMismatch.statusCode, 403);

  // Exact branch 'branch_a' succeeds
  const resBranchExact = makeMockRes();
  await sessionHandler(
    { headers: { authorization: "Bearer tok" }, body: { businessId: "biz_acme", deviceId: "dev_staff_1", branchId: "branch_a" } },
    resBranchExact
  );
  assert.equal(resBranchExact.statusCode, 200);

  // P0-D: Revoking device immediately blocks subsequent AI Proxy generation requests with 403
  await db.collection("businesses").doc("biz_acme").collection("trusted_devices").doc("dev_staff_1").update({
    revoked: true,
  });
  const aiHandler = createAiProxyHandler({
    authClient: auth,
    firestoreDb: db,
    getApiKey: () => "test_gemini_key",
    fetchImpl: async () => {
      throw new Error("Should not call upstream Gemini when device is revoked");
    },
  });
  const resAiBlocked = makeMockRes();
  await aiHandler(
    {
      headers: { authorization: "Bearer tok" },
      body: { businessId: "biz_acme", model: "gemini-2.5-flash", prompt: "Generate ad" },
    },
    resAiBlocked
  );
  assert.equal(resAiBlocked.statusCode, 403);
});

test("Stage 11A-6A: actor session explicitly checks Firebase token revocation", async () => {
  let revocationCheckRequested = false;

  const auth = {
    verifyIdToken: async (_token, checkRevoked) => {
      revocationCheckRequested = checkRevoked === true;
      throw new Error("Firebase token revoked");
    },
  };

  const handler = createEstablishActorSessionHandler(auth, makeMockDb());

  const res = makeMockRes();

  await handler(
    {
      headers: { authorization: "Bearer revoked-token" },
      body: {
        businessId: "biz_revoked_test",
        deviceId: "dev_revoked_test",
      },
    },
    res
  );

  assert.equal(revocationCheckRequested, true);
  assert.equal(res.statusCode, 401);
});
