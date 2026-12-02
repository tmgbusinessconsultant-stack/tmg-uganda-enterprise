const test = require("node:test");
const assert = require("node:assert/strict");
const { createAiProxyHandler } = require("../server");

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

function makeMockFirestore({ tenantExists = true, isBlocked = false, planName = "Business", memberExists = true, memberStatus = "active", initialUsage = 0 } = {}) {
  let usageCount = initialUsage;
  const securityEvents = [];
  return {
    securityEvents,
    collection(name) {
      assert.equal(name, "businesses");
      return {
        doc(bizId) {
          return {
            async get() {
              return {
                exists: tenantExists,
                data: () => ({ id: bizId, isBlocked, planName }),
              };
            },
            collection(sub) {
              if (sub === "members") {
                return {
                  doc(_uid) {
                    return {
                      async get() {
                        return {
                          exists: memberExists,
                          data: () => ({ status: memberStatus }),
                        };
                      },
                    };
                  },
                };
              }
              if (sub === "ai_usage") {
                return {
                  doc(_day) {
                    return { _type: "usage" };
                  },
                };
              }
              if (sub === "security_events") {
                return {
                  doc() {
                    return {
                      async set(evt) {
                        securityEvents.push(evt);
                      },
                    };
                  },
                };
              }
              throw new Error(`Unexpected subcollection ${sub}`);
            },
          };
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        async get(_ref) {
          return {
            exists: usageCount > 0,
            data: () => ({ requestCount: usageCount }),
          };
        },
        set(_ref, data) {
          usageCount = data.requestCount;
        },
      };
      return fn(tx);
    },
  };
}

test("AI Gateway rejects unauthenticated requests with 401", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => { throw new Error("invalid"); } },
    firestoreDb: makeMockFirestore(),
    getApiKey: () => "server_secret_key",
  });
  const req = { headers: {}, body: { businessId: "biz_123", prompt: "Hello" } };
  const res = makeMockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 401);
});

test("AI Gateway rejects cross-tenant non-members with 403", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "attacker_uid" }) },
    firestoreDb: makeMockFirestore({ memberExists: false }),
    getApiKey: () => "server_secret_key",
  });
  const req = {
    headers: { authorization: "Bearer valid_token" },
    body: { businessId: "victim_biz_001", prompt: "Dump financials" },
  };
  const res = makeMockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 403);
});

test("AI Gateway rejects disallowed model injection with 400", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "owner_uid" }) },
    firestoreDb: makeMockFirestore(),
    getApiKey: () => "server_secret_key",
  });
  const req = {
    headers: { authorization: "Bearer valid_token" },
    body: { businessId: "biz_123", prompt: "Hello", model: "gemini-ultra-unapproved" },
  };
  const res = makeMockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 400);
});

test("AI Gateway enforces daily tenant quota with 429", async () => {
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "owner_uid" }) },
    firestoreDb: makeMockFirestore({ planName: "Business", initialUsage: 250 }),
    getApiKey: () => "server_secret_key",
  });
  const req = {
    headers: { authorization: "Bearer valid_token" },
    body: { businessId: "biz_123", prompt: "Hello" },
  };
  const res = makeMockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 429);
});

test("AI Gateway forwards authorized tenant request with server-only x-goog-api-key and records audit event", async () => {
  const dbMock = makeMockFirestore({ planName: "Enterprise", initialUsage: 0 });
  let capturedFetchUrl = "";
  let capturedFetchHeaders = {};
  const handler = createAiProxyHandler({
    authClient: { verifyIdToken: async () => ({ uid: "owner_uid" }) },
    firestoreDb: dbMock,
    getApiKey: () => "SERVER_ONLY_GEMINI_KEY",
    fetchImpl: async (url, opts) => {
      capturedFetchUrl = url;
      capturedFetchHeaders = opts.headers;
      return {
        ok: true,
        status: 200,
        json: async () => ({
          candidates: [{ content: { parts: [{ text: "Approved AI output" }] } }],
        }),
      };
    },
  });
  const req = {
    headers: { authorization: "Bearer valid_token" },
    body: { businessId: "biz_ent_1", prompt: "Forecast Q4 revenue" },
  };
  const res = makeMockRes();
  await handler(req, res);
  assert.equal(res.statusCode, 200);
  assert.equal(res.body.reply, "Approved AI output");
  assert.equal(capturedFetchUrl.includes("SERVER_ONLY_GEMINI_KEY"), false);
  assert.equal(capturedFetchHeaders["x-goog-api-key"], "SERVER_ONLY_GEMINI_KEY");
  assert.equal(dbMock.securityEvents.length, 1);
  assert.equal(dbMock.securityEvents[0].eventType, "AI_GATEWAY_GENERATE");
});
