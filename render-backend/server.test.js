const test = require("node:test");
const assert = require("node:assert/strict");
const { ALLOWED_AI_MODELS, createAiProxyHandler, createAdminAuditHandler } = require("./server");

function mockRes() {
  return {
    statusCode: 200,
    body: null,
    status(code) { this.statusCode = code; return this; },
    json(payload) { this.body = payload; return this; },
  };
}

test("ALLOWED_AI_MODELS aligns with Flutter production chain", () => {
  assert.equal(ALLOWED_AI_MODELS.has("gemini-2.5-flash"), true);
  assert.equal(ALLOWED_AI_MODELS.has("gemini-2.5-flash-lite"), true);
  assert.equal(ALLOWED_AI_MODELS.has("gemini-3.5-flash-lite"), false);
});

test("AI Proxy rejects missing Firebase ID token with 401", async () => {
  const handler = createAiProxyHandler({});
  const req = { headers: {}, body: { businessId: "biz_123", prompt: "Hi" } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 401);
});

test("AI Proxy rejects invalid Firebase ID token with 401", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => { throw new Error("bad token"); } },
  });
  const req = { headers: { authorization: "Bearer bad" }, body: { businessId: "biz_123", prompt: "Hi" } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 401);
});

test("AI Proxy rejects disallowed AI models with 400", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1" }) },
  });
  const req = {
    headers: { authorization: "Bearer good" },
    body: { businessId: "biz_123", model: "unapproved-model", prompt: "Hi" },
  };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 400);
});

test("AI Proxy rejects suspended tenant with 403", async () => {
  const fakeDb = {
    collection: () => ({
      doc: () => ({
        get: async () => ({ exists: true, data: () => ({ isBlocked: true }) }),
        collection: () => ({ doc: () => ({ get: async () => ({ exists: true, data: () => ({ status: "active" }) }) }) }),
      }),
    }),
  };
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1" }) },
    firestoreDb: fakeDb,
  });
  const req = {
    headers: { authorization: "Bearer good" },
    body: { businessId: "biz_123", model: "gemini-2.5-flash", prompt: "Hi" },
  };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});

test("AI Proxy rejects disabled AI consent with 403", async () => {
  const fakeDb = {
    collection: () => ({
      doc: () => ({
        get: async () => ({ exists: true, data: () => ({ isBlocked: false, aiConsentGranted: false }) }),
        collection: () => ({ doc: () => ({ get: async () => ({ exists: true, data: () => ({ status: "active" }) }) }) }),
      }),
    }),
  };
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1" }) },
    firestoreDb: fakeDb,
  });
  const req = {
    headers: { authorization: "Bearer good" },
    body: { businessId: "biz_123", model: "gemini-2.5-flash", prompt: "Hi" },
  };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});
test("Admin Auditor rejects missing token with 401", async () => {
  const handler = createAdminAuditHandler({});
  const req = { headers: {}, body: {} };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 401);
});

test("Admin Auditor rejects non-Super-Admin user with 403", async () => {
  const fakeDb = {
    collection: () => ({
      doc: () => ({ get: async () => ({ exists: false }) }),
    }),
  };
  const handler = createAdminAuditHandler({
    authClient: { verifyIdToken: async () => ({ uid: "regular_owner_1" }) },
    firestoreDb: fakeDb,
  });
  const req = { headers: { authorization: "Bearer valid" }, body: {} };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});

test("Admin Auditor returns verified Gemini report for authorized Super Admin", async () => {
  const fakeDb = {
    collection: (name) => {
      if (name === "platform_admins") {
        return {
          doc: () => ({
            get: async () => ({ exists: true, data: () => ({ active: true, role: "SUPER_ADMIN" }) }),
          }),
        };
      }
      return {
        where: () => ({ limit: () => ({ get: async () => ({ size: 0 }) }) }),
        limit: () => ({ get: async () => ({ size: 2, docs: [] }) }),
      };
    },
  };
  const handler = createAdminAuditHandler({
    authClient: { verifyIdToken: async () => ({ uid: "super_admin_1" }) },
    firestoreDb: fakeDb,
    getApiKey: () => "test_gemini_key",
    fetchImpl: async () => ({
      ok: true,
      status: 200,
      json: async () => ({
        candidates: [{ content: { parts: [{ text: "1. CRITICAL ISSUES: None" }] } }],
      }),
    }),
  });
  const req = { headers: { authorization: "Bearer valid" }, body: { clientDiagnostics: { appHealthy: true } } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 200);
  assert.equal(res.body.status, "OK");
  assert.match(res.body.aiReport, /CRITICAL ISSUES/);
});