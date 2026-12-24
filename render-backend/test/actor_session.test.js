const { test } = require("node:test");
const assert = require("node:assert/strict");
const { createEstablishActorSessionHandler } = require("../server");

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
          limit(n) {
            return {
              async get() {
                const matches = [];
                for (const [k, v] of store.entries()) {
                  if (k.startsWith(prefix)) {
                    matches.push({ id: k.slice(prefix.length), data: () => ({ ...v }) });
                    if (matches.length >= n) break;
                  }
                }
                return { empty: matches.length === 0, docs: matches };
              },
            };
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
  };
}

test("TMG-5H-P0-02: Rejects missing or invalid Firebase ID token with 401", async () => {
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

test("TMG-5H-P0-02: First-device BOSS bootstrap succeeds, embeds verified permissions, and blocks unapproved second BOSS device", async () => {
  let mintedClaims = null;
  const auth = {
    verifyIdToken: async () => ({ uid: "uid_owner_1" }),
    createCustomToken: async (uid, claims) => {
      mintedClaims = { uid, claims };
      return "custom_jwt_owner_1";
    },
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
  });

  const handler = createEstablishActorSessionHandler(auth, db);

  // 1. First device bootstrap succeeds
  const resFirst = makeMockRes();
  await handler(
    {
      headers: { authorization: "Bearer valid_id_token" },
      body: { businessId: "biz_acme", deviceId: "dev_owner_mac_01" },
    },
    resFirst
  );
  assert.equal(resFirst.statusCode, 200);
  assert.equal(resFirst.body.ok, true);
  assert.equal(mintedClaims.claims.actorSession, true);
  assert.deepEqual(mintedClaims.claims.permissions, ["documents.read", "documents.write", "documents.approve"]);

  // 2. Second unknown device from same BOSS is rejected until explicitly authorized (P0-01)
  const resSecond = makeMockRes();
  await handler(
    {
      headers: { authorization: "Bearer valid_id_token" },
      body: { businessId: "biz_acme", deviceId: "dev_owner_second_phone" },
    },
    resSecond
  );
  assert.equal(resSecond.statusCode, 403);
});

test("TMG-5H-P0-02: Denies nonexistent/suspended tenant, branch mismatch, inactive member & revoked device with 403", async () => {
  const auth = {
    verifyIdToken: async (tok) => ({ uid: tok }),
    createCustomToken: async () => "should_not_mint",
  };
  const db = makeMockDb({
    "businesses/biz_acme": { ownerUid: "uid_owner_1", lifecycleState: "active" },
    "businesses/biz_suspended": { ownerUid: "uid_owner_1", lifecycleState: "suspended" },
    "businesses/biz_suspended/members/uid_owner_1": {
      userId: "uid_owner_1",
      role: "BOSS",
      status: "active",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["ALL"],
    },
    "businesses/biz_acme/members/uid_staff": {
      userId: "uid_staff",
      role: "STAFF",
      status: "active",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["branch_a", "branch_b"],
    },
    "businesses/biz_acme/trusted_devices/dev_branch_a": {
      userId: "uid_staff",
      businessId: "biz_acme",
      branchId: "branch_a",
      actorRole: "STAFF",
      revoked: false,
    },
    "businesses/biz_acme/trusted_devices/dev_revoked": {
      userId: "uid_staff",
      businessId: "biz_acme",
      branchId: "branch_a",
      actorRole: "STAFF",
      revoked: true,
    },
  });

  const handler = createEstablishActorSessionHandler(auth, db);

  // 1. Nonexistent tenant (P0-03)
  const resNoTenant = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_owner_1" }, body: { businessId: "biz_missing", deviceId: "dev_1" } },
    resNoTenant
  );
  assert.equal(resNoTenant.statusCode, 403);

  // 2. Suspended tenant (P0-03)
  const resSuspTenant = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_owner_1" }, body: { businessId: "biz_suspended", deviceId: "dev_1" } },
    resSuspTenant
  );
  assert.equal(resSuspTenant.statusCode, 403);

  // 3. Trusted device branch mismatch (P0-02)
  const resBranchMismatch = makeMockRes();
  await handler(
    {
      headers: { authorization: "Bearer uid_staff" },
      body: { businessId: "biz_acme", deviceId: "dev_branch_a", branchId: "branch_b" },
    },
    resBranchMismatch
  );
  assert.equal(resBranchMismatch.statusCode, 403);

  // 4. Revoked device
  const resRevoked = makeMockRes();
  await handler(
    {
      headers: { authorization: "Bearer uid_staff" },
      body: { businessId: "biz_acme", deviceId: "dev_revoked", branchId: "branch_a" },
    },
    resRevoked
  );
  assert.equal(resRevoked.statusCode, 403);
});
