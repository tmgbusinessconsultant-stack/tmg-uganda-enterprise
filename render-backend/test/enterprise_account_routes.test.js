"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const express = require("express");
const { registerEnterpriseAccountRoutes } = require("../enterprise_account_routes");

function makeFirestoreMock() {
  const store = new Map();

  function docRef(path) {
    return {
      path,
      collection(sub) {
        return colRef(`${path}/${sub}`);
      },
      async get() {
        const val = store.get(path);
        return {
          exists: val !== undefined,
          data: () => (val !== undefined ? JSON.parse(JSON.stringify(val)) : undefined),
        };
      },
      async set(data) {
        store.set(path, JSON.parse(JSON.stringify(data)));
      },
    };
  }

  function colRef(prefix) {
    return {
      doc(id) {
        return docRef(`${prefix}/${id}`);
      },
      async get() {
        const docs = [];
        for (const [k, v] of store.entries()) {
          if (k.startsWith(`${prefix}/`) && !k.slice(prefix.length + 1).includes("/")) {
            docs.push({ data: () => JSON.parse(JSON.stringify(v)) });
          }
        }
        return { docs };
      },
    };
  }

  return {
    store,
    collection(name) {
      return colRef(name);
    },
    async runTransaction(fn) {
      const tx = {
        get: (ref) => ref.get(),
        set: (ref, data) => {
          store.set(ref.path, JSON.parse(JSON.stringify(data)));
        },
      };
      return await fn(tx);
    },
  };
}

test("Production Step 2: Server-side Enterprise Account enforces tenant membership, Gate J country/currency, idempotency & maker-checker payouts", async () => {
  const db = makeFirestoreMock();
  db.store.set("businesses/biz_doha_01/members/uid_amina", { role: "BOSS", status: "active" });
  db.store.set("businesses/biz_doha_01/members/uid_tariq", { role: "MANAGER", status: "active" });

  const authClient = {
    verifyIdToken: async (token, checkRevoked) => {
      assert.equal(checkRevoked, true);
      if (token === "tok_amina") return { uid: "uid_amina" };
      if (token === "tok_tariq") return { uid: "uid_tariq" };
      if (token === "tok_outsider") return { uid: "uid_outsider" };
      throw new Error("Invalid token");
    },
  };

  const app = express();
  app.use(express.json());
  registerEnterpriseAccountRoutes({ app, authClient, firestoreDb: db });

  const srv = await new Promise((resolve) => {
    const s = app.listen(0, "127.0.0.1", () => resolve(s));
  });
  const baseUrl = `http://127.0.0.1:${srv.address().port}`;

  try {
    // 1. Cross-tenant outsider rejected
    const crossRes = await fetch(`${baseUrl}/api/accounts/open`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_outsider" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        legalOwnerName: "Doha Group",
        countryCode: "QA",
        currencyCode: "QAR",
        verifiedPayoutDestination: "QA58DOHB00001234567890ABCDEFG",
      }),
    });
    assert.equal(crossRes.status, 403);

    // 2. Gate J unapproved country/currency rejected
    const gateJRes = await fetch(`${baseUrl}/api/accounts/open`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-XX-01",
        legalOwnerName: "Doha Group",
        countryCode: "XX",
        currencyCode: "USD",
        verifiedPayoutDestination: "XX0000",
      }),
    });
    assert.equal(gateJRes.status, 403);

    // 3. Valid Qatar QAR Enterprise Account opens
    const openRes = await fetch(`${baseUrl}/api/accounts/open`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        legalOwnerName: "Doha Group",
        countryCode: "QA",
        currencyCode: "QAR",
        verifiedPayoutDestination: "QA58DOHB00001234567890ABCDEFG",
      }),
    });
    assert.equal(openRes.status, 201);

    // 4. Collection + Settlement + Idempotent replay
    await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "col_1",
        type: "pendingCollection",
        amountMinor: 50000,
        referenceId: "QPAY-01",
      }),
    });
    await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "settle_1",
        type: "settlementRelease",
        amountMinor: 50000,
        referenceId: "QPAY-SETTLE-01",
      }),
    });
    // Replay settle_1 -> duplicate: true, does not double-credit
    const replayRes = await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "settle_1",
        type: "settlementRelease",
        amountMinor: 50000,
        referenceId: "QPAY-SETTLE-01",
      }),
    });
    const replayBody = await replayRes.json();
    assert.equal(replayBody.duplicate, true);

    // 5. Self-approval maker-checker violation rejected (403)
    const selfPayoutRes = await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_amina" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "pay_1",
        type: "reservePayout",
        amountMinor: 20000,
        referenceId: "PAYOUT-01",
        makerUid: "uid_amina",
      }),
    });
    assert.equal(selfPayoutRes.status, 403);

    // 6. Distinct checker (uid_tariq) approves & completes payout
    const reserveRes = await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_tariq" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "pay_1",
        type: "reservePayout",
        amountMinor: 20000,
        referenceId: "PAYOUT-01",
        makerUid: "uid_amina",
      }),
    });
    assert.equal(reserveRes.status, 201);

    const completeRes = await fetch(`${baseUrl}/api/accounts/movements`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Bearer tok_tariq" },
      body: JSON.stringify({
        businessId: "biz_doha_01",
        accountId: "EA-QA-01",
        idempotencyKey: "pay_1_done",
        type: "completePayout",
        amountMinor: 20000,
        referenceId: "DOHB-WIRE-01",
        makerUid: "uid_amina",
      }),
    });
    assert.equal(completeRes.status, 201);

    // 7. Verify authoritative balance = 300.00 QAR (30000 minor)
    const balRes = await fetch(`${baseUrl}/api/accounts/biz_doha_01/EA-QA-01/balance`, {
      headers: { Authorization: "Bearer tok_amina" },
    });
    const balBody = await balRes.json();
    assert.equal(balBody.balance.availableMinor, 30000);
    assert.equal(balBody.balance.reservedMinor, 0);
  } finally {
    srv.close();
  }
});
