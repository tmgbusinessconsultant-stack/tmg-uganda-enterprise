const assert = require("assert");
const http = require("http");
const Module = require("module");
const memStore = {};
function fakeDoc(col, id) {
  const key = col + "/" + id;
  return {
    get: async () => ({ exists: key in memStore, id, data: () => memStore[key] || {} }),
    set: async (data) => { memStore[key] = { ...(memStore[key] || {}), ...data }; },
    create: async (data) => { if (key in memStore) throw new Error("Already exists"); memStore[key] = { ...data }; },
    update: async (data) => { memStore[key] = { ...(memStore[key] || {}), ...data }; },
    collection: (sub) => fakeCollection(key + "/" + sub),
  };
}
function fakeCollection(name) {
  return {
    doc: (id = "auto_" + Date.now() + "_" + Math.random().toString(36).slice(2, 6)) => fakeDoc(name, id),
    where: (field, op, val) => ({
      get: async () => {
        const prefix = name + "/";
        const docs = Object.entries(memStore).filter(([k, v]) => k.startsWith(prefix) && !k.slice(prefix.length).includes("/") && v[field] === val).map(([k, v]) => ({ id: k.slice(prefix.length), data: () => v }));
        return { empty: docs.length === 0, docs };
      },
      limit: () => ({ get: async () => ({ empty: true, docs: [] }) }),
    }),
    add: async (data) => { const id = "mock_" + Date.now(); memStore[name + "/" + id] = data; return { id }; },
  };
}
class FakeFirestore {
  collection(n) { return fakeCollection(n); }
  async runTransaction(fn) {
    const tx = { get: async (ref) => ref.get(), create: async (ref, data) => ref.create(data), set: async (ref, data) => ref.set(data), update: async (ref, data) => ref.update(data) };
    return fn(tx);
  }
}
let mockVerifyUser = { uid: "uid_owner_day1", email: "owner@tmgdemo.com", email_verified: false, firebase: { sign_in_provider: "password" } };
const origLoad = Module._load;
Module._load = function (request, parent, isMain) {
  // FIX 2: Mock ALL Firebase entry points, not just "firebase-admin"
  if (request === "firebase-admin" || request === "firebase-admin/app" || request === "firebase-admin/auth" || request === "firebase-admin/firestore" || request === "@google-cloud/firestore") {
    const fsFn = () => new FakeFirestore();
    fsFn.FieldValue = { serverTimestamp: () => "SERVER_TS" };
    return {
      apps: [], initializeApp: () => ({}), getApp: () => ({}),
      getAuth: () => ({ verifyIdToken: async () => mockVerifyUser }),
      auth: () => ({ verifyIdToken: async () => mockVerifyUser }),
      firestore: fsFn, getFirestore: () => new FakeFirestore(),
      FieldValue: { serverTimestamp: () => "SERVER_TS" },
      credential: { cert: () => ({}), applicationDefault: () => ({}) },
    };
  }
  return origLoad.apply(this, arguments);
};
function reqJson(method, url, token, bodyObj) {
  const payload = bodyObj ? JSON.stringify(bodyObj) : null;
  const headers = {};
  if (token) headers["Authorization"] = `Bearer ${token}`;
  if (payload) { headers["Content-Type"] = "application/json"; headers["Content-Length"] = Buffer.byteLength(payload); }
  return new Promise((resolve, reject) => {
    const r = http.request(url, { method, headers }, (res) => { let d = ""; res.on("data", (c) => (d += c)); res.on("end", () => resolve({ status: res.statusCode, body: JSON.parse(d || "{}") })); });
    r.on("error", reject); if (payload) r.write(payload); r.end();
  });
}
(async () => {
  const { app } = require("./server.js");
  const server = app.listen(0);
  await new Promise((r) => server.on("listening", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    const unverified = await reqJson("POST", `${base}/provisionTenantOwner`, "tok_1", { businessId: "biz_qatar_01", displayName: "Doha Logistics Ltd", phone: "+97470454450" });
    assert.strictEqual(unverified.status, 403, "Unverified should be 403, got " + unverified.status + " " + JSON.stringify(unverified.body));
    console.log("1. Unverified email activation guard OK (403 until verified)");
    mockVerifyUser.email_verified = true;
    const provisioned = await reqJson("POST", `${base}/provisionTenantOwner`, "tok_1", { businessId: "biz_qatar_01", displayName: "Doha Logistics Ltd", phone: "+97470454450", planName: "Business", currencyCode: "QAR", countryCode: "QA" });
    assert.strictEqual(provisioned.status, 201, JSON.stringify(provisioned.body));
    console.log("2. Email verified -> Cloud tenant provisioned OK (201)");
    const resync = await reqJson("POST", `${base}/provisionTenantOwner`, "tok_1", { businessId: "biz_qatar_01", displayName: "Doha Logistics Ltd", phone: "+97470454450" });
    assert.strictEqual(resync.status, 201, JSON.stringify(resync.body));
    console.log("3. Idempotent owner re-sync OK (201)");
    mockVerifyUser = { uid: "uid_attacker_99", email: "other@evil.com", email_verified: true, firebase: { sign_in_provider: "password" } };
    const hijack = await reqJson("POST", `${base}/provisionTenantOwner`, "tok_2", { businessId: "biz_qatar_01", displayName: "Hijacked" });
    assert.strictEqual(hijack.status, 409, JSON.stringify(hijack.body));
    console.log("4. Tenant ownership hijack protection OK (409)");
    mockVerifyUser = { uid: "uid_owner_day1", email: "owner@tmgdemo.com", email_verified: true, firebase: { sign_in_provider: "password" } };
    // FIX 1: Backticks around template literal
    const nextDay = await reqJson("GET", `${base}/api/my-tenants`, "tok_1");
    assert.strictEqual(nextDay.status, 200, JSON.stringify(nextDay.body));
    assert.strictEqual(nextDay.body.tenants.length, 1);
    assert.strictEqual(nextDay.body.tenants[0].id, "biz_qatar_01");
    assert.strictEqual(nextDay.body.tenants[0].currencyCode, "QAR");
    console.log("5. Next-day return multi-device tenant hydration OK ->", nextDay.body.tenants[0].name);
    console.log("\nALL 5 AUTH, EMAIL ACTIVATION & NEXT-DAY SYNC TESTS PASSED 100%!");
  } finally { server.close(); }
})().catch((e) => { console.error(e); process.exit(1); });