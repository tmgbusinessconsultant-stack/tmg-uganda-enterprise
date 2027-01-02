const test = require("node:test");
const assert = require("node:assert/strict");
const { app } = require("../server");

function createFakeFirestore() {
  const store = new Map();
  const docRef = (path) => ({
    path,
    async get() {
      return {
        exists: store.has(path),
        data: () => store.get(path),
      };
    },
    async set(data, opts) {
      const prev = opts && opts.merge && store.has(path) ? store.get(path) : {};
      store.set(path, { ...prev, ...data });
    },
  });
  return {
    _store: store,
    collection(col) {
      return {
        doc(id) {
          return docRef(`${col}/${id || `auto_${store.size + 1}`}`);
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        get: (ref) => ref.get(),
        set: (ref, data, opts) => ref.set(data, opts),
      };
      return fn(tx);
    },
  };
}

test("Phase 1 P0-001/002: rejects unknown plans instead of silently defaulting to business", async () => {
  const db = createFakeFirestore();
  const res = await app.locals.activateVerifiedSubscription({
    eventId: "evt_unknown_plan_1",
    provider: "stripe",
    reference: "pi_1",
    uid: "uid_1",
    businessId: "biz_1",
    planId: "hacker_tier",
    amount: 999,
    currency: "USD",
    firestoreDb: db,
  });
  assert.equal(res.activated, false);
  assert.match(res.error, /Unknown or unbillable planId/);
});

test("Phase 1 P0-002: rejects underpaid subscription webhook", async () => {
  const db = createFakeFirestore();
  const res = await app.locals.activateVerifiedSubscription({
    eventId: "evt_underpaid_1",
    provider: "stripe",
    reference: "pi_underpaid",
    uid: "uid_1",
    businessId: "biz_1",
    planId: "enterprise",
    billingCycle: "monthly",
    amount: 10,
    currency: "USD",
    firestoreDb: db,
  });
  assert.equal(res.activated, false);
  assert.match(res.error, /Underpaid subscription/);
});

test("Phase 1 P0-002/003: activates valid subscription transactionally & prevents duplicate payment reuse", async () => {
  const db = createFakeFirestore();
  const first = await app.locals.activateVerifiedSubscription({
    eventId: "evt_ok_1",
    provider: "stripe",
    reference: "pi_valid_1",
    uid: "uid_1",
    businessId: "biz_1",
    planId: "enterprise",
    billingCycle: "monthly",
    amount: 79,
    currency: "USD",
    firestoreDb: db,
  });
  assert.equal(first.activated, true);
  assert.equal(first.planId, "enterprise");
  assert.equal(db._store.get("businesses/biz_1").planName, "Enterprise");

  // Replay under a different eventId with same payment reference must be rejected as duplicate
  const replay = await app.locals.activateVerifiedSubscription({
    eventId: "evt_ok_2_different_id",
    provider: "stripe",
    reference: "pi_valid_1",
    uid: "uid_1",
    businessId: "biz_1",
    planId: "enterprise",
    billingCycle: "monthly",
    amount: 79,
    currency: "USD",
    firestoreDb: db,
  });
  assert.equal(replay.duplicate, true);
});

test("Phase 1 P0-002: rejects expired Stripe webhook timestamps outside 300s tolerance", () => {
  const now = 1700000000;
  assert.equal(app.locals.verifyStripeWebhookTimestamp(now - 100, 300, now), true);
  assert.equal(app.locals.verifyStripeWebhookTimestamp(now - 600, 300, now), false);
});
