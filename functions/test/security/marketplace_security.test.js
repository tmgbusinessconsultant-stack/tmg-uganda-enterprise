const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const admin = require("firebase-admin");

const PROJECT_ID = process.env.GCLOUD_PROJECT || "demo-tmg-security";
const FIRESTORE_HOST = process.env.FIRESTORE_EMULATOR_HOST || "127.0.0.1:8080";
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST || "127.0.0.1:9099";
const FUNCTIONS_URL = ["http://127.0.0.1:5001", PROJECT_ID, "us-central1"].join("/");

if (!admin.apps.length) {
  admin.initializeApp({ projectId: PROJECT_ID });
}
const db = admin.firestore();

async function createTrustedTenantOwner(suffix, tag) {
  const email = `mkt_${tag}_${suffix}@tmg.test`;
  const password = "LocalTestOnly!742";
  const rootUser = await admin.auth().createUser({
    email,
    emailVerified: true,
    password,
  });

  const signInRes = await fetch(
    `http://${AUTH_HOST}/identitytoolkit.${"googleapis.com"}/v1/accounts:signInWithPassword?key=fake-api-key`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    }
  );
  assert.equal(signInRes.status, 200);
  const rootIdToken = (await signInRes.json()).idToken;

  const businessId = `biz_${tag}_${suffix}`;
  const deviceId = `dev_${crypto.randomBytes(10).toString("hex")}`;

  const provRes = await fetch(`${FUNCTIONS_URL}/provisionTenantOwner`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${rootIdToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      businessId,
      displayName: `Marketplace ${tag.toUpperCase()} Corp`,
    }),
  });
  assert.equal(provRes.status, 201);

  const sessionRes = await fetch(`${FUNCTIONS_URL}/issueTenantSession`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${rootIdToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      businessId,
      actorId: "owner",
      actorPin: "1234",
      branchId: "ALL",
      deviceId,
    }),
  });
  const sessionBody = await sessionRes.json();
  assert.equal(
    sessionRes.status,
    200,
    `issueTenantSession failed: HTTP ${sessionRes.status}; ${JSON.stringify({
      error: sessionBody.error,
      code: sessionBody.code,
      message: sessionBody.message,
    })}`
  );
  const { customToken } = sessionBody;

  const customRes = await fetch(
    `http://${AUTH_HOST}/identitytoolkit.${"googleapis.com"}/v1/accounts:signInWithCustomToken?key=fake-api-key`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ token: customToken, returnSecureToken: true }),
    }
  );
  assert.equal(customRes.status, 200);
  const actorPayload = await customRes.json();
  const claims = JSON.parse(
    Buffer.from(actorPayload.idToken.split(".")[1], "base64url").toString("utf8")
  );
  const actorUid = actorPayload.localId || claims.user_id || claims.sub;
  assert.equal(claims.actorSession, true);
  assert.equal(claims.businessId, businessId);

  return {
    rootUid: rootUser.uid,
    uid: actorUid,
    token: actorPayload.idToken,
    businessId,
    deviceId,
  };
}

async function firestoreRequest(docPath, token, method = "GET", body = null) {
  const url = `http://${FIRESTORE_HOST}/v1/projects/${PROJECT_ID}/databases/(default)/documents/${docPath}`;
  const headers = { "Content-Type": "application/json" };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  return fetch(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
}

test("Marketplace Security Rules Matrix: Trusted RFQs, Chat Impersonation, Tenant Isolation & Analytics", async (t) => {
  const suffix = Date.now();
  const seller = await createTrustedTenantOwner(suffix, "seller");
  const buyerA = await createTrustedTenantOwner(suffix, "buyera");
  const buyerB = await createTrustedTenantOwner(suffix, "buyerb");

  t.after(async () => {
    for (const actor of [seller, buyerA, buyerB]) {
      await admin.auth().deleteUser(actor.rootUid).catch(() => {});
      if (actor.uid !== actor.rootUid) {
        await admin.auth().deleteUser(actor.uid).catch(() => {});
      }
    }
  });

  // 1. Guest creating privileged RFQ with spoofed buyerBusinessId -> Denied (403)
  const guestPrivilegedRfq = await firestoreRequest(
    `marketplace_rfqs?documentId=rfq_guest_spoof_${suffix}`,
    null,
    "POST",
    {
      fields: {
        rfqId: { stringValue: `rfq_guest_spoof_${suffix}` },
        sellerBusinessId: { stringValue: seller.businessId },
        buyerBusinessId: { stringValue: buyerA.businessId },
        buyerName: { stringValue: "Spoof Guest" },
        buyerPhone: { stringValue: "+97450009999" },
        status: { stringValue: "PENDING" },
        totalAmount: { integerValue: "500" },
      },
    }
  );
  assert.equal(guestPrivilegedRfq.status, 403);

  // 2. Guest creating unprivileged public RFQ -> Allowed (200), but Guest reading RFQ -> Denied (403)
  const guestRfqId = `rfq_guest_valid_${suffix}`;
  const guestValidCreate = await firestoreRequest(
    `marketplace_rfqs?documentId=${guestRfqId}`,
    null,
    "POST",
    {
      fields: {
        rfqId: { stringValue: guestRfqId },
        sellerBusinessId: { stringValue: seller.businessId },
        buyerName: { stringValue: "Guest Buyer" },
        buyerPhone: { stringValue: "+97450008888" },
        status: { stringValue: "PENDING" },
        totalAmount: { integerValue: "350" },
      },
    }
  );
  assert.equal(guestValidCreate.status, 200);

  const guestRead = await firestoreRequest(`marketplace_rfqs/${guestRfqId}`, null, "GET");
  assert.equal(guestRead.status, 403);

  // 3. Trusted Buyer A creates valid RFQ -> Allowed (200)
  const rfqAId = `rfq_auth_a_${suffix}`;
  const buyerACreate = await firestoreRequest(
    `marketplace_rfqs?documentId=${rfqAId}`,
    buyerA.token,
    "POST",
    {
      fields: {
        rfqId: { stringValue: rfqAId },
        sellerBusinessId: { stringValue: seller.businessId },
        buyerBusinessId: { stringValue: buyerA.businessId },
        buyerUid: { stringValue: buyerA.uid },
        buyerName: { stringValue: "Buyer A Corp" },
        buyerPhone: { stringValue: "+97450001111" },
        status: { stringValue: "PENDING" },
        totalAmount: { integerValue: "1200" },
      },
    }
  );
  assert.equal(buyerACreate.status, 200);

  // 4. Buyer B reading Buyer A's RFQ -> Denied (403)
  const buyerBReadA = await firestoreRequest(`marketplace_rfqs/${rfqAId}`, buyerB.token, "GET");
  assert.equal(buyerBReadA.status, 403);

  // 5. Buyer A modifying immutable sellerBusinessId -> Denied (403)
  const tamperSeller = await firestoreRequest(
    `marketplace_rfqs/${rfqAId}?updateMask.fieldPaths=sellerBusinessId`,
    buyerA.token,
    "PATCH",
    {
      fields: {
        sellerBusinessId: { stringValue: buyerB.businessId },
      },
    }
  );
  assert.equal(tamperSeller.status, 403);

  // 6. Seller sends valid SELLER chat message -> Allowed (200), but impersonating BUYER role -> Denied (403)
  const validSellerChat = await firestoreRequest(
    `marketplace_rfqs/${rfqAId}/messages?documentId=msg_seller_ok_${suffix}`,
    seller.token,
    "POST",
    {
      fields: {
        senderUid: { stringValue: seller.uid },
        senderRole: { stringValue: "SELLER" },
        text: { stringValue: "Quotation attached for 1,200 QAR." },
      },
    }
  );
  assert.equal(validSellerChat.status, 200);

  const spoofChatRole = await firestoreRequest(
    `marketplace_rfqs/${rfqAId}/messages?documentId=msg_spoof_${suffix}`,
    seller.token,
    "POST",
    {
      fields: {
        senderUid: { stringValue: seller.uid },
        senderRole: { stringValue: "BUYER" },
        text: { stringValue: "Impersonating buyer" },
      },
    }
  );
  assert.equal(spoofChatRole.status, 403);

  // 7. Cross-tenant Buyer B reading private chat message -> Denied (403)
  const buyerBReadMsg = await firestoreRequest(
    `marketplace_rfqs/${rfqAId}/messages/msg_seller_ok_${suffix}`,
    buyerB.token,
    "GET"
  );
  assert.equal(buyerBReadMsg.status, 403);

  // 8. Unauthorized analytics write by cross-tenant Buyer B -> Denied (403)
  const unauthAnalytics = await firestoreRequest(
    `marketplace_analytics/${seller.businessId}`,
    buyerB.token,
    "PATCH",
    {
      fields: {
        businessId: { stringValue: seller.businessId },
        storefrontViews: { integerValue: "99999" },
        productViews: { integerValue: "0" },
        whatsappClicks: { integerValue: "0" },
        websiteClicks: { integerValue: "0" },
        quoteRequests: { integerValue: "0" },
      },
    }
  );
  assert.equal(unauthAnalytics.status, 403);
});
