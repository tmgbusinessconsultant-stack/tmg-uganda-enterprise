const assert = require("assert");
const http = require("http");
const Module = require("module");

const memStore = {};
function fakeDoc(col, id) {
  const key = col + "/" + id;
  return {
    get: async () => ({ exists: key in memStore, data: () => memStore[key] || {} }),
    set: async (data) => { memStore[key] = { ...(memStore[key] || {}), ...data }; },
    update: async (data) => { memStore[key] = { ...(memStore[key] || {}), ...data }; },
  };
}
function fakeCollection(name) {
  return {
    doc: (id = "auto_" + Date.now()) => fakeDoc(name, id),
    where: () => ({ limit: () => ({ get: async () => ({ empty: true, docs: [] }) }) }),
    add: async (data) => { const id = "mock_" + Date.now(); memStore[name + "/" + id] = data; return { id }; },
  };
}
class FakeFirestore {
  collection(n) { return fakeCollection(n); }
  async runTransaction(fn) {
    const tx = {
      get: async (ref) => ref.get(),
      set: (ref, data) => { ref.set(data); },
      update: (ref, data) => { ref.update(data); },
    };
    return fn(tx);
  }
}

const origLoad = Module._load;
Module._load = function (request, parent, isMain) {
  if (request === "firebase-admin") {
    return {
      apps: [],
      initializeApp: () => ({}),
      firestore: () => new FakeFirestore(),
      auth: () => ({ verifyIdToken: async () => ({ uid: "test_uid" }) }),
      credential: { cert: () => ({}), applicationDefault: () => ({}) },
    };
  }
  return origLoad.apply(this, arguments);
};

let captureMode = "SUCCESS";
global.fetch = async (url) => {
  const u = String(url);
  if (u.includes("/v1/oauth2/token")) return { ok: true, status: 200, json: async () => ({ access_token: "mock_pp_token_123" }) };
  if (u.endsWith("/v2/checkout/orders")) return { ok: true, status: 201, json: async () => ({ id: "ORDER_TEST_999", status: "CREATED", links: [{ rel: "approve", href: "https://paypal.com/approve" }] }) };
  if (u.includes("/v2/checkout/orders/ORDER_TEST_999/capture")) {
    if (captureMode === "DECLINED") return { ok: false, status: 422, json: async () => ({ name: "UNPROCESSABLE_ENTITY", message: "declined", details: [{ issue: "INSTRUMENT_DECLINED" }] }) };
    return { ok: true, status: 201, json: async () => ({ id: "ORDER_TEST_999", status: "COMPLETED", purchase_units: [{ custom_id: "uid_alice_01|biz_acme_01|business|monthly", payments: { captures: [{ id: "CAP_777", amount: { currency_code: "USD", value: "19.00" } }] } }] }) };
  }
  throw new Error("Unexpected fetch: " + u);
};

function get(path) { return new Promise((resolve, reject) => { http.get(path, (res) => { let d = ""; res.on("data", (c) => d += c); res.on("end", () => resolve({ status: res.statusCode, body: d })); }).on("error", reject); }); }
function postJson(path, obj) { const b = JSON.stringify(obj); return new Promise((resolve, reject) => { const req = http.request(path, { method: "POST", headers: { "Content-Type": "application/json", "Content-Length": Buffer.byteLength(b) } }, (res) => { let d = ""; res.on("data", (c) => d += c); res.on("end", () => resolve({ status: res.statusCode, body: JSON.parse(d || "{}") })); }); req.on("error", reject); req.write(b); req.end(); }); }

(async () => {
  const mod = require("./server.js");
  const app = mod.app || mod;
  const server = app.listen(0); await new Promise((r) => server.on("listening", r));
  const port = server.address().port; const base = `http://127.0.0.1:${port}`;
  try {
    const gw = await get(`${base}/api/payments/gateways`); assert.strictEqual(gw.status, 200); console.log("1. Gateways discovery OK");
    const created = await postJson(`${base}/api/paypal/create-order`, { uid: "uid_alice_01", businessId: "biz_acme_01", planId: "business", billingCycle: "monthly", amountUsd: 19, appUrl: "https://tmgbusinessconsulting.com" });
    assert.strictEqual(created.status, 200, JSON.stringify(created.body)); assert.strictEqual(created.body.orderId, "ORDER_TEST_999"); console.log("2. PayPal create-order + pending ledger OK");
    const cancel = await get(`${base}/api/paypal/cancel-return?token=ORDER_TEST_999&appUrl=${encodeURIComponent("https://tmgbusinessconsulting.com")}`); assert(!cancel.body.includes(".apk")); assert(cancel.body.includes("payment_status=cancelled")); console.log("3. PayPal cancel-return clean recovery OK");
    captureMode = "DECLINED"; const decline = await get(`${base}/api/paypal/capture-return?token=ORDER_TEST_999&appUrl=${encodeURIComponent("https://tmgbusinessconsulting.com")}`); assert(decline.body.includes("INSTRUMENT_DECLINED")); assert(decline.body.includes("payment_status=failed")); console.log("4. PayPal instrument declined recovery OK");
    captureMode = "SUCCESS"; const success = await get(`${base}/api/paypal/capture-return?token=ORDER_TEST_999&appUrl=${encodeURIComponent("https://tmgbusinessconsulting.com")}`); assert(success.body.includes("payment_status=success")); assert(success.body.includes("BUSINESS"));
    assert.strictEqual(memStore["subscriptions/uid_alice_01"].planId, "business", "Subscription must be activated immediately!");
    assert.strictEqual(memStore["businesses/biz_acme_01"].planName, "Business", "Business planName must be upgraded immediately!");
    console.log("5. PayPal instant capture + subscription & business activation + clean return OK");
    console.log("\nALL 5 PAYMENT END-TO-END TESTS PASSED 100%!");
  } finally { server.close(); }
})().catch((e) => { console.error(e); process.exit(1); });