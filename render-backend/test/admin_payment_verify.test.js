const test = require("node:test");
const assert = require("node:assert/strict");
const { createAdminPaymentVerifyHandler } = require("../server");

function createTransactionalMockFirestore(initialCollections = {}) {
  const store = new Map();
  let txChain = Promise.resolve();

  for (const [col, docs] of Object.entries(initialCollections)) {
    const colMap = new Map();
    for (const [id, data] of Object.entries(docs)) {
      colMap.set(id, structuredClone(data));
    }
    store.set(col, colMap);
  }
  function getCol(name) {
    if (!store.has(name)) store.set(name, new Map());
    return store.get(name);
  }
  function docRef(colName, id) {
    return {
      _col: colName,
      _id: id,
      async get() {
        const col = getCol(colName);
        if (!col.has(id)) return { exists: false, data: () => undefined };
        return { exists: true, data: () => structuredClone(col.get(id)) };
      },
      async set(data, opts = {}) {
        const col = getCol(colName);
        const prev = opts.merge && col.has(id) ? col.get(id) : {};
        col.set(id, { ...prev, ...structuredClone(data) });
      },
    };
  }
  return {
    _store: store,
    collection(colName) {
      return {
        doc(id) {
          const finalId = id || `auto_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`;
          return docRef(colName, finalId);
        },
      };
    },
    // Serializes transaction read-modify-write commits like Firestore optimistic concurrency
    runTransaction(fn) {
      const run = async () => {
        const writes = [];
        const tx = {
          async get(ref) {
            return ref.get();
          },
          set(ref, data, opts = {}) {
            writes.push({ ref, data, opts });
          },
        };
        const result = await fn(tx);
        for (const w of writes) {
          await w.ref.set(w.data, w.opts);
        }
        return result;
      };
      const next = txChain.then(run, run);
      txChain = next.catch(() => {});
      return next;
    },
  };
}

function mockRes() {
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

const superAdminAuth = {
  async verifyIdToken(token) {
    if (token === "super-admin-token") {
      return { uid: "uid_super_admin", email: "hq@tmg.ug", superAdmin: true };
    }
    if (token === "tenant-owner-token") {
      return { uid: "uid_tenant_owner", email: "owner@shop.ug", superAdmin: false };
    }
    throw new Error("Invalid token");
  },
};

test("401 & 403: rejects missing/invalid token and non-Super-Admin user", async () => {
  const db = createTransactionalMockFirestore();
  const handler = createAdminPaymentVerifyHandler({ authClient: superAdminAuth, firestoreDb: db });

  const r401 = mockRes();
  await handler({ headers: {}, body: {} }, r401);
  assert.equal(r401.statusCode, 401);

  const r403 = mockRes();
  await handler(
    { headers: { authorization: "Bearer tenant-owner-token" }, body: { paymentId: "pay_1", providerReference: "ch_1" } },
    r403
  );
  assert.equal(r403.statusCode, 403);
});

test("BILL-001: rejects webhook record missing status or reusing evidence across payments", async () => {
  const db = createTransactionalMockFirestore({
    users: { uid_c1: { uid: "uid_c1", subscriptionPlanId: "free" } },
    tmg_plans: { enterprise: { planId: "enterprise", monthlyUsd: 79, yearlyUsd: 790, isEnabled: true } },
    payments: {
      pay_no_status: { paymentId: "pay_no_status", uid: "uid_c1", provider: "stripe", planId: "enterprise", billingCycle: "monthly", amount: 79, currency: "USD", status: "PENDING" },
      pay_reused: { paymentId: "pay_reused", uid: "uid_c1", provider: "stripe", planId: "enterprise", billingCycle: "monthly", amount: 79, currency: "USD", status: "PENDING" },
    },
    payment_webhooks: {
      stripe_ch_no_status: { provider: "stripe", reference: "ch_no_status", amount: 79, currency: "USD", uid: "uid_c1" },
      stripe_ch_consumed: { provider: "stripe", reference: "ch_consumed", amount: 79, currency: "USD", uid: "uid_c1", status: "SUCCEEDED", consumedByPaymentId: "pay_earlier" },
    },
  });
  const handler = createAdminPaymentVerifyHandler({ authClient: superAdminAuth, firestoreDb: db });

  const r1 = mockRes();
  await handler({ headers: { authorization: "Bearer super-admin-token" }, body: { paymentId: "pay_no_status", providerReference: "ch_no_status" } }, r1);
  assert.equal(r1.statusCode, 400);
  assert.match(r1.body.error, /Incomplete provider settlement/i);

  const r2 = mockRes();
  await handler({ headers: { authorization: "Bearer super-admin-token" }, body: { paymentId: "pay_reused", providerReference: "ch_consumed" } }, r2);
  assert.equal(r2.statusCode, 400);
  assert.match(r2.body.error, /already been consumed/i);
});

test("BILL-002 & BILL-003: rejects unknown/disabled plans, unsupported currencies & non-USD underpayments", async () => {
  const db = createTransactionalMockFirestore({
    users: { uid_c1: { uid: "uid_c1", subscriptionPlanId: "free" } },
    tmg_plans: {
      enterprise: { planId: "enterprise", monthlyUsd: 79, yearlyUsd: 790, isEnabled: true },
      legacy_disabled: { planId: "legacy_disabled", monthlyUsd: 10, yearlyUsd: 100, isEnabled: false },
    },
    payments: {
      pay_unknown: { paymentId: "pay_unknown", uid: "uid_c1", provider: "stripe", planId: "vip_unlisted", billingCycle: "monthly", amount: 79, currency: "USD", status: "PENDING" },
      pay_disabled: { paymentId: "pay_disabled", uid: "uid_c1", provider: "stripe", planId: "legacy_disabled", billingCycle: "monthly", amount: 10, currency: "USD", status: "PENDING" },
      pay_ugx_low: { paymentId: "pay_ugx_low", uid: "uid_c1", provider: "mobile_money", planId: "enterprise", billingCycle: "monthly", amount: 50000, currency: "UGX", status: "PENDING" },
      pay_bad_ccy: { paymentId: "pay_bad_ccy", uid: "uid_c1", provider: "stripe", planId: "enterprise", billingCycle: "monthly", amount: 79, currency: "XYZ", status: "PENDING" },
    },
    payment_webhooks: {
      stripe_ch_u1: { provider: "stripe", reference: "ch_u1", amount: 79, currency: "USD", uid: "uid_c1", status: "SUCCEEDED" },
      stripe_ch_d1: { provider: "stripe", reference: "ch_d1", amount: 10, currency: "USD", uid: "uid_c1", status: "SUCCEEDED" },
      mobile_money_mm_1: { provider: "mobile_money", reference: "mm_1", amount: 50000, currency: "UGX", uid: "uid_c1", status: "SUCCEEDED" },
      stripe_ch_c1: { provider: "stripe", reference: "ch_c1", amount: 79, currency: "XYZ", uid: "uid_c1", status: "SUCCEEDED" },
    },
  });
  const handler = createAdminPaymentVerifyHandler({ authClient: superAdminAuth, firestoreDb: db });

  for (const [paymentId, providerReference, pattern] of [
    ["pay_unknown", "ch_u1", /Unknown subscription plan/i],
    ["pay_disabled", "ch_d1", /disabled or archived/i],
    ["pay_ugx_low", "mm_1", /below authoritative/i],
    ["pay_bad_ccy", "ch_c1", /Unsupported payment currency/i],
  ]) {
    const r = mockRes();
    await handler({ headers: { authorization: "Bearer super-admin-token" }, body: { paymentId, providerReference } }, r);
    assert.equal(r.statusCode, 400);
    assert.match(r.body.error, pattern);
  }
});

test("BILL-004: simultaneous duplicate requests yield one 200 activation and one 409 conflict", async () => {
  const db = createTransactionalMockFirestore({
    users: { uid_c1: { uid: "uid_c1", subscriptionPlanId: "free" } },
    tmg_plans: { enterprise: { planId: "enterprise", monthlyUsd: 79, yearlyUsd: 790, isEnabled: true } },
    payments: {
      pay_race: { paymentId: "pay_race", uid: "uid_c1", businessId: "biz_1", provider: "stripe", planId: "enterprise", billingCycle: "monthly", amount: 79, currency: "USD", status: "PENDING" },
    },
    payment_webhooks: {
      stripe_ch_race: { provider: "stripe", reference: "ch_race", amount: 79, currency: "USD", uid: "uid_c1", status: "SUCCEEDED" },
    },
  });
  const handler = createAdminPaymentVerifyHandler({ authClient: superAdminAuth, firestoreDb: db });

  const rA = mockRes();
  const rB = mockRes();
  await Promise.all([
    handler({ headers: { authorization: "Bearer super-admin-token" }, body: { paymentId: "pay_race", providerReference: "ch_race" } }, rA),
    handler({ headers: { authorization: "Bearer super-admin-token" }, body: { paymentId: "pay_race", providerReference: "ch_race" } }, rB),
  ]);

  const statuses = [rA.statusCode, rB.statusCode].sort();
  assert.deepEqual(statuses, [200, 409]);
  assert.equal(db._store.get("audit_logs").size, 1);
});