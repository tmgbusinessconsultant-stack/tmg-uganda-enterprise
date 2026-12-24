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
        return {
          doc(id) {
            return makeDocRef(`${docPath}/${sub}/${id}`);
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

test("TMG-5H-P0-01: Rejects missing or invalid Firebase ID token with 401", async () => {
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

test("TMG-5H-P0-01: Active BOSS enrolls first device and receives custom actor token with claims", async () => {
  let mintedClaims = null;
  const auth = {
    verifyIdToken: async () => ({ uid: "uid_owner_1" }),
    createCustomToken: async (uid, claims) => {
      mintedClaims = { uid, claims };
      return "custom_jwt_owner_1";
    },
  };
  const db = makeMockDb({
    "businesses/biz_acme": { bossName: "Acme Retail Group" },
    "businesses/biz_acme/members/uid_owner_1": {
      userId: "uid_owner_1",
      role: "BOSS",
      status: "active",
      permissions: ["documents.read", "documents.write", "documents.approve"],
      branchIds: ["ALL"],
    },
  });

  const handler = createEstablishActorSessionHandler(auth, db);
  const res = makeMockRes();
  await handler(
    {
      headers: { authorization: "Bearer valid_id_token" },
      body: { businessId: "biz_acme", deviceId: "dev_owner_mac_01" },
    },
    res
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.ok, true);
  assert.equal(res.body.customToken, "custom_jwt_owner_1");
  assert.equal(mintedClaims.claims.actorSession, true);
  assert.equal(mintedClaims.claims.businessId, "biz_acme");
  assert.equal(mintedClaims.claims.role, "BOSS");
  assert.equal(mintedClaims.claims.deviceId, "dev_owner_mac_01");
  assert.equal(db.store.get("businesses/biz_acme/trusted_devices/dev_owner_mac_01").revoked, false);
});

test("TMG-5H-P0-01: Denies inactive member, unknown business, untrusted non-owner device & revoked device with 403", async () => {
  const auth = {
    verifyIdToken: async (tok) => ({ uid: tok }),
    createCustomToken: async () => "should_not_mint",
  };
  const db = makeMockDb({
    "businesses/biz_acme/members/uid_suspended": {
      userId: "uid_suspended",
      role: "BOSS",
      status: "suspended",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["ALL"],
    },
    "businesses/biz_acme/members/uid_staff": {
      userId: "uid_staff",
      role: "STAFF",
      status: "active",
      permissions: ["documents.read", "documents.write"],
      branchIds: ["branch_main"],
    },
    "businesses/biz_acme/trusted_devices/dev_revoked": {
      userId: "uid_staff",
      businessId: "biz_acme",
      branchId: "branch_main",
      actorRole: "STAFF",
      revoked: true,
    },
  });

  const handler = createEstablishActorSessionHandler(auth, db);

  // 1. Suspended member
  const resSuspended = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_suspended" }, body: { businessId: "biz_acme", deviceId: "dev_new_1" } },
    resSuspended
  );
  assert.equal(resSuspended.statusCode, 403);

  // 2. Unknown business
  const resUnknownBiz = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_staff" }, body: { businessId: "biz_unknown", deviceId: "dev_new_1" } },
    resUnknownBiz
  );
  assert.equal(resUnknownBiz.statusCode, 403);

  // 3. Untrusted device for STAFF
  const resUntrusted = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_staff" }, body: { businessId: "biz_acme", deviceId: "dev_unapproved_laptop" } },
    resUntrusted
  );
  assert.equal(resUntrusted.statusCode, 403);

  // 4. Revoked device
  const resRevoked = makeMockRes();
  await handler(
    { headers: { authorization: "Bearer uid_staff" }, body: { businessId: "biz_acme", deviceId: "dev_revoked" } },
    resRevoked
  );
  assert.equal(resRevoked.statusCode, 403);
});
