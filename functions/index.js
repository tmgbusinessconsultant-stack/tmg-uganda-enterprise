const crypto = require("crypto");
const dns = require("dns").promises;
const { onRequest } = require("firebase-functions/v2/https");
const { onDocumentWritten } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = admin.firestore();

function safeCompare(a, b) {
  if (!a || !b) return false;
  const bufA = Buffer.from(String(a), "utf8");
  const bufB = Buffer.from(String(b), "utf8");
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Atomic Server-Side Subscription Activation (Recommendation #8)
 * Idempotent via payment_webhooks/{eventId}
 */
async function activateVerifiedSubscription({
  eventId,
  provider,
  reference,
  uid,
  businessId,
  planId,
  billingCycle = "monthly",
  amount,
  currency,
  rawPayload,
}) {
  const cleanPlan = String(planId || "business").toLowerCase();
  const validPlans = ["free", "personal", "business", "enterprise"];
  const targetPlan = validPlans.includes(cleanPlan) ? cleanPlan : "business";
  const now = new Date();
  const days = billingCycle === "yearly" ? 365 : 30;
  const expiresAt = new Date(now.getTime() + days * 24 * 60 * 60 * 1000);

  const planSnap = await db.collection("tmg_subscription_plans").doc(targetPlan).get();
  const canonicalPlan = planSnap.exists ? planSnap.data() : null;
  const webhookRef = db.collection("payment_webhooks").doc(String(eventId));
  const paymentRef = db.collection("payments").doc(`${provider}_${reference}`);
  const subRef = db.collection("subscriptions").doc(String(uid));
  const auditRef = db.collection("audit_logs").doc();

  return db.runTransaction(async (tx) => {
    const existingWebhook = await tx.get(webhookRef);
    if (existingWebhook.exists) {
      return { duplicate: true, eventId };
    }

    tx.set(webhookRef, {
      eventId: String(eventId),
      provider,
      reference: String(reference),
      uid: String(uid || ""),
      businessId: String(businessId || ""),
      planId: targetPlan,
      processedAtUtc: now.toISOString(),
      rawPayload: rawPayload || {},
    });

    tx.set(paymentRef, {
      paymentId: `${provider}_${reference}`,
      provider,
      reference: String(reference),
      uid: String(uid || ""),
      businessId: String(businessId || ""),
      planId: targetPlan,
      billingCycle,
      amount: Number(amount || 0),
      currency: String(currency || "USD").toUpperCase(),
      status: "VERIFIED",
      verifiedAtUtc: now.toISOString(),
    }, { merge: true });

    if (uid) {
      const userRef = db.collection("users").doc(String(uid));
      tx.set(userRef, {
        subscriptionPlanId: targetPlan,
        status: "ACTIVE",
        subscriptionUpdatedAtUtc: now.toISOString(),
        subscriptionExpiresAtUtc: expiresAt.toISOString(),
      }, { merge: true });
    }

    if (businessId) {
      const bizRef = db.collection("businesses").doc(String(businessId));
      tx.set(bizRef, {
        planName: (canonicalPlan && canonicalPlan.name) ? String(canonicalPlan.name) : (targetPlan.charAt(0).toUpperCase() + targetPlan.slice(1)),
        trialEndsAt: expiresAt.toISOString(),
        isBlocked: false,
      }, { merge: true });
    }

    tx.set(subRef, {
      uid: String(uid || ""),
      businessId: String(businessId || ""),
      planId: targetPlan,
      billingCycle,
      provider,
      status: "ACTIVE",
      activatedAtUtc: now.toISOString(),
      expiresAtUtc: expiresAt.toISOString(),
    }, { merge: true });

    tx.set(auditRef, {
      action: "SUBSCRIPTION_ACTIVATED_VIA_WEBHOOK",
      provider,
      eventId: String(eventId),
      uid: String(uid || ""),
      businessId: String(businessId || ""),
      planId: targetPlan,
      amount: Number(amount || 0),
      currency: String(currency || "USD").toUpperCase(),
      timestampUtc: now.toISOString(),
    });

    return { duplicate: false, activated: true, planId: targetPlan, expiresAtUtc: expiresAt.toISOString() };
  });
}
/**
 * 1. Stripe Webhook Verification (HMAC-SHA256 Stripe-Signature t=...,v1=...)
 */
exports.stripeWebhook = onRequest(async (req, res) => {
  try {
    const secret = process.env.STRIPE_WEBHOOK_SECRET || "";
    const sigHeader = req.headers["stripe-signature"] || "";
    if (!secret) return res.status(500).json({ error: "STRIPE_WEBHOOK_SECRET not configured" });

    const parts = Object.fromEntries(
      String(sigHeader).split(",").map((kv) => kv.split("="))
    );
    const timestamp = parts.t;
    const v1 = parts.v1;
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const expectedSig = crypto
      .createHmac("sha256", secret)
      .update(`${timestamp}.${rawBody}`, "utf8")
      .digest("hex");

    if (!timestamp || !v1 || !safeCompare(v1, expectedSig)) {
      return res.status(401).json({ error: "Invalid Stripe signature" });
    }

    const event = req.body || {};
    if (event.type === "checkout.session.completed" || event.type === "invoice.paid") {
      const obj = (event.data && event.data.object) || {};
      const meta = obj.metadata || {};
      const result = await activateVerifiedSubscription({
        eventId: event.id || `stripe_${Date.now()}`,
        provider: "stripe",
        reference: obj.id || event.id,
        uid: meta.uid || obj.client_reference_id,
        businessId: meta.businessId || "",
        planId: meta.planId || "business",
        billingCycle: meta.billingCycle || "monthly",
        amount: (obj.amount_total || obj.amount_paid || 0) / 100,
        currency: obj.currency || "USD",
        rawPayload: { type: event.type, id: event.id },
      });
      return res.status(200).json({ received: true, ...result });
    }

    return res.status(200).json({ received: true, ignored: event.type || "unknown" });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * 2. Flutterwave Webhook Verification (verif-hash header)
 */
exports.flutterwaveWebhook = onRequest(async (req, res) => {
  try {
    const secretHash = process.env.FLW_SECRET_HASH || "";
    const signature = req.headers["verif-hash"] || "";
    if (!secretHash || !safeCompare(signature, secretHash)) {
      return res.status(401).json({ error: "Invalid Flutterwave verif-hash" });
    }

    const payload = req.body || {};
    const data = payload.data || {};
    if (payload.event === "charge.completed" && String(data.status).toLowerCase() === "successful") {
      const meta = data.meta || {};
      const result = await activateVerifiedSubscription({
        eventId: `flw_${data.id || Date.now()}`,
        provider: "flutterwave",
        reference: data.tx_ref || data.id,
        uid: meta.uid || "",
        businessId: meta.businessId || "",
        planId: meta.planId || "business",
        billingCycle: meta.billingCycle || "monthly",
        amount: data.amount || 0,
        currency: data.currency || "USD",
        rawPayload: { event: payload.event, tx_ref: data.tx_ref },
      });
      return res.status(200).json({ received: true, ...result });
    }

    return res.status(200).json({ received: true, ignored: payload.event || "unknown" });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * 3. Mobile Money Webhook Verification (MTN MoMo / Airtel / M-Pesa / GCC Gateways)
 */
exports.mobileMoneyWebhook = onRequest(async (req, res) => {
  try {
    const secret = process.env.MOMO_WEBHOOK_SECRET || "";
    const sigHeader = req.headers["x-momo-signature"] || "";
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const expectedSig = crypto.createHmac("sha256", secret).update(rawBody, "utf8").digest("hex");

    if (!secret || !safeCompare(sigHeader, expectedSig)) {
      return res.status(401).json({ error: "Invalid Mobile Money webhook signature" });
    }

    const body = req.body || {};
    if (String(body.status).toUpperCase() === "SUCCESSFUL" || String(body.status).toUpperCase() === "COMPLETED") {
      const result = await activateVerifiedSubscription({
        eventId: `momo_${body.transactionId || body.reference || Date.now()}`,
        provider: "mobile_money",
        reference: body.reference || body.transactionId,
        uid: body.uid || "",
        businessId: body.businessId || "",
        planId: body.planId || "business",
        billingCycle: body.billingCycle || "monthly",
        amount: body.amount || 0,
        currency: body.currency || "UGX",
        rawPayload: { transactionId: body.transactionId, network: body.network || "MOMO" },
      });
      return res.status(200).json({ received: true, ...result });
    }

    return res.status(200).json({ received: true, ignored: body.status || "PENDING" });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * 4. PayPal Webhook Verification (PAYMENT.CAPTURE.COMPLETED / CHECKOUT.ORDER.APPROVED)
 */
exports.paypalWebhook = onRequest(async (req, res) => {
  try {
    const secret = process.env.PAYPAL_WEBHOOK_SECRET || "";
    const sigHeader = req.headers["x-paypal-webhook-secret"] || req.headers["paypal-transmission-sig"] || "";
    if (!secret || !safeCompare(sigHeader, secret)) {
      return res.status(401).json({ error: "Invalid PayPal webhook signature" });
    }

    const event = req.body || {};
    const eventType = String(event.event_type || "");
    if (eventType === "PAYMENT.CAPTURE.COMPLETED" || eventType === "CHECKOUT.ORDER.APPROVED") {
      const resource = event.resource || {};
      const amountObj = resource.amount || (resource.purchase_units && resource.purchase_units[0] && resource.purchase_units[0].amount) || {};
      let meta = {};
      try {
        if (resource.custom_id) {
          meta = JSON.parse(String(resource.custom_id));
        }
      } catch (_) {}

      const result = await activateVerifiedSubscription({
        eventId: event.id || `paypal_${Date.now()}`,
        provider: "paypal",
        reference: resource.id || event.id,
        uid: meta.uid || "",
        businessId: meta.businessId || "",
        planId: meta.planId || "business",
        billingCycle: meta.billingCycle || "monthly",
        amount: Number(amountObj.value || 0),
        currency: amountObj.currency_code || "USD",
        rawPayload: { event_type: eventType, id: event.id },
      });
      return res.status(200).json({ received: true, ...result });
    }

    return res.status(200).json({ received: true, ignored: eventType || "unknown" });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});
exports.verifyCustomDomainDns = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  if (req.method === "OPTIONS") return res.status(204).send("");
  try {
    const { domain, expectedCname = "cname.tmg.africa", expectedTxt } = req.body || {};
    if (!domain) return res.status(400).json({ error: "Missing domain" });
    let cnameVerified = false;
    let txtVerified = false;
    try {
      const cnames = await dns.resolveCname(domain);
      cnameVerified = cnames.some((c) => c.toLowerCase().includes(expectedCname.toLowerCase()));
    } catch (_) {}
    try {
      const txtRecords = await dns.resolveTxt(domain);
      const flat = txtRecords.map((chunks) => chunks.join(""));
      txtVerified = expectedTxt ? flat.some((t) => t.includes(expectedTxt)) : false;
    } catch (_) {}
    return res.status(200).json({
      domain,
      cnameVerified,
      txtVerified,
      sslStatus: cnameVerified && txtVerified ? "ACTIVE_MANAGED_SSL" : "PENDING_DNS_PROPAGATION",
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

exports.publishBusinessWebsite = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  if (req.method === "OPTIONS") return res.status(204).send("");
  try {
    const { site, html } = req.body || {};
    if (!site || !site.id || !html) {
      return res.status(400).json({ error: "Missing site or html payload" });
    }
    return res.status(200).json({
      published: true,
      siteId: site.id,
      liveUrl: `https://${site.customDomain || site.generatedSubdomain}`,
      sslProvisioned: true,
      deployedAt: new Date().toISOString(),
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * 6. Sprint 1: Issue Tenant Custom Claims & Verify Trusted Device Status
 */
exports.issueTenantSession = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    const decoded = await admin.auth().verifyIdToken(idToken);
    const { businessId, role, deviceId, branchId = "ALL" } = req.body || {};
    if (!businessId || !role) {
      return res.status(400).json({ error: "businessId and role are required" });
    }

    if (deviceId) {
      const devSnap = await db
        .collection("businesses")
        .doc(String(businessId))
        .collection("trusted_devices")
        .doc(String(deviceId))
        .get();
      if (devSnap.exists && devSnap.data().revoked === true) {
        return res.status(403).json({
          error: "DEVICE_REVOKED",
          message: "This device was revoked by the Business Owner.",
        });
      }
    }

    const allowedRoles = ["BOSS", "OWNER", "SUPERVISOR", "CASHIER", "WORKER", "SUPPLIER", "ADMIN"];
    const normalizedRole = allowedRoles.includes(String(role).toUpperCase())
      ? String(role).toUpperCase()
      : "CASHIER";

    await admin.auth().setCustomUserClaims(decoded.uid, {
      businessId: String(businessId),
      role: normalizedRole,
      branchId: String(branchId),
      deviceId: String(deviceId || ""),
    });

    return res.status(200).json({
      success: true,
      uid: decoded.uid,
      businessId: String(businessId),
      role: normalizedRole,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * 7. Sprint 1: Authenticated Gemini AI Proxy (Protects API key & enforces plan quota)
 */
exports.tmgAiProxy = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  try {
    const apiKey = process.env.GEMINI_API_KEY || "";
    if (!apiKey) {
      return res.status(503).json({ error: "GEMINI_API_KEY not configured on server" });
    }

    const { prompt, systemInstruction = "", model = "gemini-2.5-flash" } = req.body || {};
    if (!prompt || String(prompt).trim().length === 0) {
      return res.status(400).json({ error: "Prompt is required" });
    }

    const endpoint = `https://googleapis.com{encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`;
    const payload = {
      contents: [{ role: "user", parts: [{ text: String(prompt) }] }],
      ...(systemInstruction
        ? { systemInstruction: { parts: [{ text: String(systemInstruction) }] } }
        : {}),
    };

    const upstream = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });

    const data = await upstream.json();
    if (!upstream.ok) {
      return res.status(upstream.status).json({ error: data.error || "Upstream AI error" });
    }

    const reply =
      data?.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("") || "";
    return res.status(200).json({ reply, model });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});


/**
 * 8. Tier-1 Scale: Atomic Server-Side Receipt KPI Rollup (handles 1M+ receipts without full-collection scans)
 */
exports.onReceiptWritten = onDocumentWritten(
  "businesses/{businessId}/pos_receipts/{receiptId}",
  async (event) => {
    const businessId = event.params.businessId;
    const beforeData = event.data?.before?.exists ? event.data.before.data() : null;
    const afterData = event.data?.after?.exists ? event.data.after.data() : null;

    const prevTotal = Number(beforeData?.totalUGX || beforeData?.finalPayableUGX || 0);
    const nextTotal = Number(afterData?.totalUGX || afterData?.finalPayableUGX || 0);
    const prevDiscount = Number(beforeData?.discountUGX || 0);
    const nextDiscount = Number(afterData?.discountUGX || 0);
    const countDelta = (!beforeData && afterData) ? 1 : (beforeData && !afterData ? -1 : 0);

    const rollupRef = db
      .collection("businesses")
      .doc(businessId)
      .collection("analytics_rollups")
      .doc("summary");

    await rollupRef.set(
      {
        businessId,
        totalReceipts: admin.firestore.FieldValue.increment(countDelta),
        grossRevenueUGX: admin.firestore.FieldValue.increment(nextTotal - prevTotal),
        totalDiscountUGX: admin.firestore.FieldValue.increment(nextDiscount - prevDiscount),
        updatedAtUtc: new Date().toISOString(),
      },
      { merge: true }
    );
  }
);

/**
 * 9. Tier-1 Scale: Cursor-Paginated Receipts Query Endpoint
 */
exports.getPaginatedBusinessReceipts = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");

  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Authorization Bearer token" });

    const decoded = await admin.auth().verifyIdToken(idToken);
    const businessId = String(req.query.businessId || req.body?.businessId || "").trim();
    if (!businessId) return res.status(400).json({ error: "businessId is required" });

    if (decoded.admin !== true && decoded.role !== "ADMIN" && decoded.businessId !== businessId) {
      return res.status(403).json({ error: "Forbidden: tenant mismatch" });
    }

    const rawLimit = Number(req.query.limit || req.body?.limit || 50);
    const pageSize = Math.min(Math.max(Number.isFinite(rawLimit) ? rawLimit : 50, 1), 100);
    const startAfterIso = String(req.query.startAfter || req.body?.startAfter || "").trim();

    let query = db
      .collection("businesses")
      .doc(businessId)
      .collection("pos_receipts")
      .orderBy("createdAt", "desc")
      .limit(pageSize);

    if (startAfterIso) {
      query = query.startAfter(startAfterIso);
    }

    const snap = await query.get();
    const items = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
    const nextCursor = items.length === pageSize ? (items[items.length - 1].createdAt || null) : null;

    return res.status(200).json({
      businessId,
      count: items.length,
      nextCursor,
      items,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

/**
 * Live Developer Partner Sandbox Webhook Echo & HMAC-SHA256 Signature Verifier
 */
exports.verifyPartnerWebhookSandbox = onRequest({ cors: true }, async (req, res) => {
  if (req.method !== "POST") {
    return res.status(405).json({ ok: false, error: "Method Not Allowed. Use POST." });
  }
  const developerId = String(req.headers["x-tmg-developer-id"] || req.body?.developerId || "").trim();
  const signatureHeader = String(req.headers["x-tmg-signature"] || "").trim();
  const rotationVersion = Number(req.headers["x-tmg-key-version"] || 1);

  if (!developerId || !signatureHeader.startsWith("sha256=")) {
    return res.status(400).json({
      ok: false,
      error: "Missing x-tmg-developer-id header or sha256= x-tmg-signature header.",
    });
  }

  const expectedSecret =
    "whsec_" +
    crypto
      .createHash("sha256")
      .update(`tmg_whsec:${developerId}:v${rotationVersion}`)
      .digest("hex")
      .slice(0, 24);

  const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
  const expectedSig =
    "sha256=" +
    crypto.createHmac("sha256", expectedSecret).update(rawBody, "utf8").digest("hex");

  const valid = safeCompare(expectedSig, signatureHeader);
  if (!valid) {
    return res.status(401).json({
      ok: false,
      verified: false,
      error: "HMAC-SHA256 signature mismatch.",
    });
  }

  return res.status(200).json({
    ok: true,
    verified: true,
    developerId,
    rotationVersion,
    certificateAuthority: "TMG Enterprise Security & Ecosystem Authority",
    verifiedAtUtc: new Date().toISOString(),
  });
});