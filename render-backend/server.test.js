const test = require("node:test");
const assert = require("node:assert/strict");
const { ALLOWED_AI_MODELS, createAiProxyHandler, createAdminAuditHandler, createLicenseIssueHandler } = require("./server");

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
test("License Issuer rejects unverified email identity with 403", async () => {
  const handler = createLicenseIssueHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1", email_verified: false }) },
  });
  const req = { headers: { authorization: "Bearer valid" }, body: { businessId: "biz_1" } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});

test("License Issuer rejects expired subscription with 403", async () => {
  const pastIso = new Date(Date.now() - 86400000).toISOString();
  const fakeDb = {
    collection: (name) => ({
      doc: () => ({
        get: async () => ({
          exists: true,
          data: () => (name === "subscriptions" ? { status: "active", planId: "business", expiresAt: pastIso } : { isBlocked: false, planId: "business" }),
        }),
        collection: () => ({
          doc: () => ({ get: async () => ({ exists: true, data: () => ({ status: "active" }) }) }),
        }),
      }),
    }),
  };
  const handler = createLicenseIssueHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1", email_verified: true }) },
    firestoreDb: fakeDb,
  });
  const req = { headers: { authorization: "Bearer valid" }, body: { businessId: "biz_1" } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});

test("License Issuer returns RSA-2048 signed license for verified active subscriber", async () => {
  const { generateKeyPairSync, verify } = require("node:crypto");
  const { privateKey, publicKey } = generateKeyPairSync("rsa", {
    modulusLength: 2048,
    publicKeyEncoding: { type: "spki", format: "pem" },
    privateKeyEncoding: { type: "pkcs8", format: "pem" },
  });
  const futureIso = new Date(Date.now() + 30 * 86400000).toISOString();
  const fakeDb = {
    collection: (name) => ({
      doc: () => ({
        get: async () => ({
          exists: true,
          data: () => (name === "subscriptions" ? { status: "active", planId: "business", expiresAt: futureIso } : { isBlocked: false, planId: "business" }),
        }),
        collection: () => ({
          doc: () => ({ get: async () => ({ exists: true, data: () => ({ status: "active" }) }) }),
        }),
      }),
    }),
  };
  const handler = createLicenseIssueHandler({
    authClient: { verifyIdToken: async () => ({ uid: "u1", email_verified: true }) },
    firestoreDb: fakeDb,
    getPrivateKey: () => privateKey,
  });
  const req = { headers: { authorization: "Bearer valid" }, body: { businessId: "biz_1" } };
  const res = mockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 200);
  assert.equal(res.body.tenantId, "biz_1");
  const d = res.body;
  const canonical = `${d.licenseId}|${d.tenantId}|${d.uid}|${d.planId}|${d.issuedAtUtc}|${d.expiresAtUtc}|${d.offlineGraceDays}|${d.maxMonthlyReceipts}`;
  const valid = verify("sha256", Buffer.from(canonical, "utf8"), publicKey, Buffer.from(d.signatureBase64, "base64"));
  assert.equal(valid, true);
});