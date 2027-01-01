const express = require("express");
const crypto = require("crypto");
const dns = require("dns").promises;
const admin = require("firebase-admin");

if (!admin.apps.length) {
  if (process.env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
    admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
  } else {
    admin.initializeApp({ projectId: "tmg-uganda-enterprise" });
  }
}

const db = admin.firestore();
const app = express();

app.use((req, res, next) => {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, Idempotency-Key, stripe-signature, verif-hash, x-momo-signature, x-escrow-signature, hashstring");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  if (req.method === "OPTIONS") return res.status(204).send("");
  next();
});

app.use(express.json({ limit: '70mb', verify: (req, _res, buf) => { req.rawBody = buf; } }));

function safeCompare(a, b) {
  if (!a || !b) return false;
  const bufA = Buffer.from(String(a), "utf8");
  const bufB = Buffer.from(String(b), "utf8");
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

const CANONICAL_PLAN_PRICING_USD = {
  personal: { monthly: 9, yearly: 90 },
  business: { monthly: 29, yearly: 290 },
  enterprise: { monthly: 79, yearly: 790 },
};

const SUPPORTED_BILLING_FX_PER_USD = {
  USD: 1.0,
  UGX: 3700.0,
  KES: 129.0,
  TZS: 2650.0,
  RWF: 1380.0,
  ZAR: 18.2,
  EUR: 0.92,
  GBP: 0.79,
  AED: 3.6725,
  QAR: 3.64,
  SAR: 3.75,
};

function validateCanonicalSubscriptionPayment({ planId, billingCycle = "monthly", amount, currency }) {
  const cleanPlan = String(planId || "").trim().toLowerCase();
  const planPricing = CANONICAL_PLAN_PRICING_USD[cleanPlan];
  if (!planPricing) {
    return { valid: false, reason: `Unknown or unbillable planId: ${cleanPlan || "(empty)"}` };
  }
  const cleanCycle = String(billingCycle || "monthly").trim().toLowerCase();
  if (cleanCycle !== "monthly" && cleanCycle !== "yearly") {
    return { valid: false, reason: `Unsupported billingCycle: ${cleanCycle}` };
  }
  const cleanCurrency = String(currency || "").trim().toUpperCase();
  const fxRate = SUPPORTED_BILLING_FX_PER_USD[cleanCurrency];
  if (!fxRate) {
    return { valid: false, reason: `Unsupported billing currency: ${cleanCurrency || "(empty)"}` };
  }
  const numericAmount = Number(amount);
  const canonicalPriceUsd = planPricing[cleanCycle];
  const requiredCanonicalAmount = Number((canonicalPriceUsd * fxRate).toFixed(2));
  if (!Number.isFinite(numericAmount) || numericAmount + 0.01 < requiredCanonicalAmount) {
    return {
      valid: false,
      reason: `Underpaid subscription (${numericAmount} ${cleanCurrency} < required ${requiredCanonicalAmount} ${cleanCurrency})`,
      requiredCanonicalAmount,
    };
  }
  return {
    valid: true,
    planId: cleanPlan,
    billingCycle: cleanCycle,
    currency: cleanCurrency,
    amount: numericAmount,
    requiredCanonicalAmount,
  };
}

function verifyStripeWebhookTimestamp(timestampHeader, toleranceSeconds = 300, nowSeconds = Math.floor(Date.now() / 1000)) {
  const ts = Number(timestampHeader);
  if (!Number.isFinite(ts) || ts <= 0) return false;
  return Math.abs(nowSeconds - ts) <= toleranceSeconds;
}

async function activateVerifiedSubscription({ eventId, provider, reference, uid, businessId, planId, billingCycle = "monthly", amount, currency, rawPayload, firestoreDb = db }) {
  const cleanProvider = String(provider || "").trim().toLowerCase();
  const cleanRef = String(reference || "").trim();
  const cleanEventId = String(eventId || "").trim();
  const cleanUid = String(uid || "").trim();
  const cleanBusinessId = String(businessId || "").trim();
  if (!cleanProvider || !cleanRef || !cleanEventId) {
    return { duplicate: false, activated: false, error: "Missing provider, reference, or eventId" };
  }
  if (!cleanUid && !cleanBusinessId) {
    return { duplicate: false, activated: false, error: "Missing tenant or user ownership (uid/businessId)" };
  }
  const validation = validateCanonicalSubscriptionPayment({ planId, billingCycle, amount, currency });
  if (!validation.valid) {
    return { duplicate: false, activated: false, error: validation.reason };
  }

  const targetPlan = validation.planId;
  const now = new Date();
  const days = validation.billingCycle === "yearly" ? 365 : 30;
  const expiresAt = new Date(now.getTime() + days * 24 * 60 * 60 * 1000);
  const webhookRef = firestoreDb.collection("payment_webhooks").doc(cleanEventId);
  const paymentRef = firestoreDb.collection("payments").doc(`${cleanProvider}_${cleanRef}`);
  const subRef = firestoreDb.collection("subscriptions").doc(cleanUid || cleanBusinessId || cleanRef);
  const auditRef = firestoreDb.collection("audit_logs").doc();

  return firestoreDb.runTransaction(async (tx) => {
    const existingWebhook = await tx.get(webhookRef);
    if (existingWebhook.exists) return { duplicate: true, eventId: cleanEventId };
    const existingPayment = await tx.get(paymentRef);
    if (existingPayment.exists && String((existingPayment.data() || {}).status || "").toUpperCase() === "VERIFIED") {
      return { duplicate: true, reference: cleanRef, reason: "Payment reference already consumed" };
    }
    tx.set(webhookRef, { eventId: cleanEventId, provider: cleanProvider, reference: cleanRef, uid: cleanUid, businessId: cleanBusinessId, planId: targetPlan, status: "VERIFIED", amount: validation.amount, currency: validation.currency, consumedByPaymentId: `${cleanProvider}_${cleanRef}`, processedAtUtc: now.toISOString(), rawPayload: rawPayload || {} });
    tx.set(paymentRef, { paymentId: `${cleanProvider}_${cleanRef}`, provider: cleanProvider, reference: cleanRef, uid: cleanUid, businessId: cleanBusinessId, planId: targetPlan, billingCycle: validation.billingCycle, amount: validation.amount, currency: validation.currency, status: "VERIFIED", verifiedAtUtc: now.toISOString() }, { merge: true });
    if (cleanUid) tx.set(firestoreDb.collection("users").doc(cleanUid), { subscriptionPlanId: targetPlan, status: "ACTIVE", subscriptionUpdatedAtUtc: now.toISOString(), subscriptionExpiresAtUtc: expiresAt.toISOString() }, { merge: true });
    if (cleanBusinessId) tx.set(firestoreDb.collection("businesses").doc(cleanBusinessId), { planName: targetPlan.charAt(0).toUpperCase() + targetPlan.slice(1), trialEndsAt: expiresAt.toISOString(), isBlocked: false }, { merge: true });
    tx.set(subRef, { uid: cleanUid, businessId: cleanBusinessId, planId: targetPlan, billingCycle: validation.billingCycle, provider: cleanProvider, status: "ACTIVE", activatedAtUtc: now.toISOString(), expiresAtUtc: expiresAt.toISOString() }, { merge: true });
    tx.set(auditRef, { action: "SUBSCRIPTION_ACTIVATED_VIA_UNIFIED_AUTHORITY", provider: cleanProvider, eventId: cleanEventId, reference: cleanRef, uid: cleanUid, businessId: cleanBusinessId, planId: targetPlan, amount: validation.amount, currency: validation.currency, timestampUtc: now.toISOString() });
    return { duplicate: false, activated: true, planId: targetPlan, expiresAtUtc: expiresAt.toISOString() };
  });
}

app.locals.activateVerifiedSubscription = activateVerifiedSubscription;
app.locals.validateCanonicalSubscriptionPayment = validateCanonicalSubscriptionPayment;
app.locals.verifyStripeWebhookTimestamp = verifyStripeWebhookTimestamp;

app.get("/health", (_req, res) => { res.status(200).json({ status: "ok", service: "tmg-render-backend", timestampUtc: new Date().toISOString() }); });

app.get("/health/config", async (_req, res) => {
  const hasServiceAccount = Boolean((process.env.FIREBASE_SERVICE_ACCOUNT_JSON || "").trim());
  let firestoreReachable = false;
  let firestoreError = null;
  try {
    await db.collection("tmg_platform_control").limit(1).get();
    firestoreReachable = true;
  } catch (err) {
    firestoreError = String(err && err.message ? err.message : err);
  }
  res.status(200).json({
    status: "ok",
    service: "tmg-render-backend",
    firebaseAdminInitialized: admin.apps.length > 0,
    firestoreReachable,
    firestoreError,
    configured: {
      FIREBASE_SERVICE_ACCOUNT_JSON: hasServiceAccount,
      GEMINI_API_KEY: Boolean((process.env.GEMINI_API_KEY || "").trim()),
      STRIPE_SECRET_KEY: Boolean((process.env.STRIPE_SECRET_KEY || "").trim()),
      STRIPE_WEBHOOK_SECRET: Boolean((process.env.STRIPE_WEBHOOK_SECRET || "").trim()),
      PAYPAL_CLIENT_ID: Boolean((process.env.PAYPAL_CLIENT_ID || "").trim()),
      TAP_SECRET_KEY: Boolean((process.env.TAP_SECRET_KEY || "").trim()),
      MYFATOORAH_API_KEY: Boolean((process.env.MYFATOORAH_API_KEY || "").trim()),
      ESCROW_WEBHOOK_SECRET: Boolean((process.env.ESCROW_WEBHOOK_SECRET || "").trim()),
      MOMO_API_KEY: Boolean((process.env.MOMO_API_KEY || "").trim()),
      FLW_SECRET_HASH: Boolean((process.env.FLW_SECRET_HASH || "").trim()),
    },
    timestampUtc: new Date().toISOString(),
  });
});

app.post("/webhooks/stripe", async (req, res) => {
  try {
    const secret = process.env.STRIPE_WEBHOOK_SECRET || "";
    const sigHeader = req.headers["stripe-signature"] || "";
    if (!secret) return res.status(500).json({ error: "STRIPE_WEBHOOK_SECRET not configured" });
    const parts = Object.fromEntries(String(sigHeader).split(",").map((kv) => kv.split("=")));
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const expectedSig = crypto.createHmac("sha256", secret).update(`${parts.t}.${rawBody}`, "utf8").digest("hex");
    if (!parts.t || !verifyStripeWebhookTimestamp(parts.t) || !parts.v1 || !safeCompare(parts.v1, expectedSig)) return res.status(401).json({ error: "Invalid or expired Stripe signature" });
    const event = req.body || {};
    if (event.type === "checkout.session.completed" || event.type === "invoice.paid") {
      const obj = (event.data && event.data.object) || {};
      const meta = obj.metadata || {};
      const result = await activateVerifiedSubscription({ eventId: event.id || `stripe_${Date.now()}`, provider: "stripe", reference: obj.id || event.id, uid: meta.uid || obj.client_reference_id, businessId: meta.businessId || "", planId: meta.planId || "business", billingCycle: meta.billingCycle || "monthly", amount: (obj.amount_total || obj.amount_paid || 0) / 100, currency: obj.currency || "USD", rawPayload: { type: event.type, id: event.id } });
      return res.status(200).json({ received: true, ...result });
    }
    return res.status(200).json({ received: true, ignored: event.type || "unknown" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});

 // ===== PAYPAL WEBHOOK - REAL / LIVE =====
 // Webhook URL to put in PayPal Dashboard:
 // https://tmg-render-backend.onrender.com/webhooks/paypal

 async function getPayPalAccessToken() {
   const base = process.env.PAYPAL_MODE === "live"
     ? "https://api-m.paypal.com"
     : "https://api-m.sandbox.paypal.com";
   const auth = Buffer.from(`${process.env.PAYPAL_CLIENT_ID}:${process.env.PAYPAL_CLIENT_SECRET}`).toString("base64");
   const res = await fetch(`${base}/v1/oauth2/token`, {
     method: "POST",
     headers: { Authorization: `Basic ${auth}`, "Content-Type": "application/x-www-form-urlencoded" },
     body: "grant_type=client_credentials",
   });
   const data = await res.json();
   return { token: data.access_token, base };
 }

 app.post("/api/paypal/create-order", async (req, res) => {
  try {
    const { uid = "", businessId = "", planId = "business", billingCycle = "monthly", amountUsd = 10, returnUrl, cancelUrl, appUrl = "" } = req.body || {};
    const encodedApp = appUrl ? `&appUrl=${encodeURIComponent(appUrl)}` : "";
    const { token, base } = await getPayPalAccessToken();
    if (!token) return res.status(500).json({ error: "Failed to authenticate with PayPal" });

    // PayPal custom_id max length is 127 characters
    const customId = [uid, businessId, planId, billingCycle].join("|").slice(0, 127);

    const orderRes = await fetch(`${base}/v2/checkout/orders`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        intent: "CAPTURE",
        purchase_units: [
          {
            custom_id: customId,
            description: `TMG ${planId.toUpperCase()} (${billingCycle})`,
            amount: {
              currency_code: "USD",
              value: Number(amountUsd || 10).toFixed(2),
            },
          },
        ],
        application_context: {
          brand_name: "TMG Enterprise",
          user_action: "PAY_NOW",
          return_url: returnUrl || `https://tmg-render-backend.onrender.com/api/paypal/capture-return?source=paypal${encodedApp}`,
          cancel_url: cancelUrl || `https://tmg-render-backend.onrender.com/api/paypal/cancel-return?source=paypal${encodedApp}`,
        },
      }),
    });

    const orderData = await orderRes.json();
    if (!orderRes.ok) {
      return res.status(orderRes.status).json({ error: orderData.message || "PayPal create order failed", details: orderData });
    }

    const approveLink = (orderData.links || []).find((l) => l.rel === "approve")?.href || "";
    return res.status(200).json({
      orderId: orderData.id,
      approvalUrl: approveLink,
      customId,
    });
  } catch (err) {
    console.error("PayPal create-order error:", err);
    return res.status(500).json({ error: String(err) });
  }
});
app.get("/api/paypal/cancel-return", (req, res) => {
  const appUrl = String(req.query.appUrl || "").trim();
  const safeRedirect = appUrl.startsWith("http") ? appUrl : "https://tmgbusinessconsulting.com";
  const redirectScript = safeRedirect
    ? `<script>setTimeout(() => { window.location.href = ${JSON.stringify(safeRedirect)}; }, 1200);</script>`
    : `<script>setTimeout(() => { window.close(); }, 1500);</script>`;
  const btnHtml = safeRedirect
    ? `<a href="${safeRedirect}" style="display:inline-block;margin-top:16px;padding:12px 24px;background:#0A2540;color:#fff;text-decoration:none;border-radius:8px;font-weight:bold;">Return to TMG Platform</a>`
    : `<button onclick="window.close()" style="margin-top:16px;padding:12px 24px;background:#0A2540;color:#fff;border:none;border-radius:8px;font-weight:bold;cursor:pointer;">Return to TMG App</button>`;
  return res.status(200).send(`<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Checkout Cancelled</title></head><body style="font-family:sans-serif;text-align:center;padding:48px 20px;background:#f8fafc;color:#0f172a;"><h2>Payment Cancelled</h2><p>No charge was made. Returning you to the TMG Platform...</p>${btnHtml}${redirectScript}</body></html>`);
});
app.get("/api/paypal/capture-return", async (req, res) => {
  try {
    const orderId = String(req.query.token || "");
    if (!orderId) return res.status(400).send("Missing PayPal order token.");
    const { token, base } = await getPayPalAccessToken();
    const capRes = await fetch(`${base}/v2/checkout/orders/${encodeURIComponent(orderId)}/capture`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    });
    const capData = await capRes.json();
    if (!capRes.ok && capData.name !== "UNPROCESSABLE_ENTITY") {
      return res.status(400).send(`Payment capture failed: ${capData.message || "Unknown error"}`);
    }
        const appUrl = String(req.query.appUrl || "").trim();
    const safeRedirect = appUrl.startsWith("http") ? appUrl : "https://tmgbusinessconsulting.com";
    const redirectScript = safeRedirect
      ? `<script>setTimeout(() => { window.location.href = ${JSON.stringify(safeRedirect)}; }, 1500);</script>`
      : `<script>setTimeout(() => { window.close(); }, 2000);</script>`;
    const btnHtml = safeRedirect
      ? `<a href="${safeRedirect}" style="display:inline-block;margin-top:16px;padding:12px 24px;background:#16a34a;color:#fff;text-decoration:none;border-radius:8px;font-weight:bold;">Return to TMG Platform</a>`
      : `<button onclick="window.close()" style="margin-top:16px;padding:12px 24px;background:#16a34a;color:#fff;border:none;border-radius:8px;font-weight:bold;cursor:pointer;">Return to TMG App</button>`;
    return res.status(200).send(`<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Payment Confirmed</title></head><body style="font-family:sans-serif;text-align:center;padding:48px 20px;background:#f8fafc;color:#0f172a;"><h2>ÃƒÆ’Ã‚Â¢Ãƒâ€¦Ã¢â‚¬Å“ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ Payment Confirmed!</h2><p>Your TMG subscription is activating automatically. Returning you to the TMG Platform...</p>${btnHtml}${redirectScript}</body></html>`);
  } catch (err) {
    return res.status(500).send(`Error: ${String(err)}`);
  }
});

// === PESAPAL API 3.0 SUBSCRIPTION & MARKETPLACE ROUTES ===
function getPesapalBaseUrl() {
  const env = (process.env.PESAPAL_ENV || "live").trim().toLowerCase();
  return env === "sandbox" ? "https://cybqa.pesapal.com/pesapalv3/api" : "https://pay.pesapal.com/v3/api";
}

async function getPesapalToken() {
  const key = (process.env.PESAPAL_CONSUMER_KEY || "").trim();
  const secret = (process.env.PESAPAL_CONSUMER_SECRET || "").trim();
  if (!key || !secret) return null;
  const resp = await fetch(`${getPesapalBaseUrl()}/Auth/RequestToken`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json" },
    body: JSON.stringify({ consumer_key: key, consumer_secret: secret }),
  });
  const data = await resp.json();
  return data.token || null;
}

app.post("/api/pesapal/create-order", async (req, res) => {
  try {
    const { uid = "", businessId = "", planId = "business", billingCycle = "monthly", amount = 19, currency = "UGX", customerEmail = "", customerName = "", appUrl = "" } = req.body || {};
    const token = await getPesapalToken();
    if (!token) return res.status(500).json({ error: "PESAPAL_CONSUMER_KEY / SECRET not configured on server" });

    const base = getPesapalBaseUrl();
    const ipnRes = await fetch(`${base}/URLSetup/RegisterIPN`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ url: "https://tmg-render-backend.onrender.com/webhooks/pesapal", ipn_notification_type: "POST" }),
    });
    const ipnData = await ipnRes.json();
    const ipnId = ipnData.ipn_id;
    if (!ipnId) return res.status(400).json({ error: "Failed to register Pesapal IPN", details: ipnData });

    const merchantRef = `TMG_PSP_${Date.now()}_${Math.random().toString(36).substring(2, 6).toUpperCase()}`;
    const encodedApp = appUrl ? `&appUrl=${encodeURIComponent(appUrl)}` : "";
    const callbackUrl = `https://tmg-render-backend.onrender.com/api/pesapal/capture-return?planId=${encodeURIComponent(planId)}&billingCycle=${encodeURIComponent(billingCycle)}${encodedApp}`;

    const orderRes = await fetch(`${base}/Transactions/SubmitOrderRequest`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({
        id: merchantRef,
        currency: String(currency || "UGX").toUpperCase(),
        amount: Number(amount || 19),
        description: `TMG ${planId.toUpperCase()} (${billingCycle})`,
        callback_url: callbackUrl,
        notification_id: ipnId,
        billing_address: {
          email_address: customerEmail || "billing@tmgbusinessconsulting.com",
          first_name: customerName || "TMG Client",
        },
      }),
    });

    const orderData = await orderRes.json();
    if (!orderRes.ok || !orderData.redirect_url) {
      return res.status(orderRes.status || 400).json({ error: orderData.error?.message || "Pesapal order failed", details: orderData });
    }

    await firestoreDb.collection("pesapal_orders").doc(orderData.order_tracking_id).set({
      orderTrackingId: orderData.order_tracking_id,
      merchantRef,
      uid,
      businessId,
      planId,
      billingCycle,
      amount: Number(amount || 19),
      currency: String(currency || "UGX").toUpperCase(),
      status: "PENDING",
      createdAtUtc: new Date().toISOString(),
    });

    return res.status(200).json({
      orderId: orderData.order_tracking_id,
      approvalUrl: orderData.redirect_url,
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

app.get("/api/pesapal/capture-return", (req, res) => {
  const appUrl = String(req.query.appUrl || "").trim();
  const safeRedirect = appUrl.startsWith("http") ? appUrl : "https://tmgbusinessconsulting.com";
  return res.status(200).send(`<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Pesapal Payment</title></head><body style="font-family:sans-serif;text-align:center;padding:48px 20px;background:#f8fafc;color:#0f172a;"><h2>Payment Processed</h2><p>Verifying with Pesapal and returning you to TMG Platform...</p><a href="${safeRedirect}" style="display:inline-block;margin-top:16px;padding:12px 24px;background:#16a34a;color:#fff;text-decoration:none;border-radius:8px;font-weight:bold;">Return to TMG Platform</a><script>setTimeout(() => { window.location.href = ${JSON.stringify(safeRedirect)}; }, 1500);</script></body></html>`);
});

app.get("/api/pesapal/status/:trackingId", async (req, res) => {
  try {
    const token = await getPesapalToken();
    const trackingId = req.params.trackingId;
    const stRes = await fetch(`${getPesapalBaseUrl()}/Transactions/GetTransactionStatus?orderTrackingId=${encodeURIComponent(trackingId)}`, {
      headers: { Authorization: `Bearer ${token}`, Accept: "application/json" },
    });
    const stData = await stRes.json();
    const desc = String(stData.payment_status_description || "").toUpperCase();
    const mapped = desc === "COMPLETED" ? "VERIFIED" : (["FAILED", "INVALID", "REVERSED"].includes(desc) ? "FAILED" : "PENDING");

    const snap = await firestoreDb.collection("pesapal_orders").doc(trackingId).get();
    const meta = snap.exists ? (snap.data() || {}) : {};
    if (mapped === "VERIFIED" && snap.exists) {
      await firestoreDb.collection("pesapal_orders").doc(trackingId).set({ status: "VERIFIED", verifiedAtUtc: new Date().toISOString() }, { merge: true });
    }
    return res.status(200).json({
      status: mapped,
      planId: meta.planId || "business",
      billingCycle: meta.billingCycle || "monthly",
    });
  } catch (err) {
    return res.status(500).json({ status: "PENDING", error: String(err) });
  }
});

app.post("/webhooks/pesapal", async (req, res) => {
  try {
    const payload = req.body || {};
    const trackingId = String(payload.OrderTrackingId || payload.orderTrackingId || "").trim();
    const merchantRef = String(payload.OrderMerchantReference || payload.merchantReference || "").trim();
    if (!trackingId) {
      return res.status(400).json({ error: "Missing OrderTrackingId" });
    }
    const token = await getPesapalToken();
    const base = process.env.PESAPAL_MODE === "live"
      ? "https://pesapal.com"
      : "https://pesapal.com";
    const statusRes = await fetch(
      `${base}/Transactions/GetTransactionStatus?orderTrackingId=${encodeURIComponent(trackingId)}`,
      { headers: { Authorization: `Bearer ${token}`, Accept: "application/json" } }
    );
    const statusData = await statusRes.json();
    if (Number(statusData.status_code) === 1) {
      const result = await activateVerifiedSubscription({
        eventId: `pesapal_${trackingId}`,
        provider: "pesapal",
        reference: merchantRef || trackingId,
        uid: String(payload.uid || "").trim(),
        businessId: String(payload.businessId || "").trim(),
        planId: String(payload.planId || "business").trim(),
        billingCycle: String(payload.billingCycle || "monthly").trim(),
        amount: Number(statusData.amount || 0),
        currency: String(statusData.currency || "UGX").trim(),
        rawPayload: { trackingId, merchantRef, paymentStatus: statusData.payment_status_description },
      });
      return res.status(200).json({ status: 200, received: true, ...result });
    }
    return res.status(200).json({ status: 200, received: true, ignored: statusData.payment_status_description || "PENDING" });
  } catch (err) {
    return res.status(500).json({ error: String(err && err.message ? err.message : err) });
  }
});
app.post("/webhooks/paypal", async (req, res) => {
   try {
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const event = (req.body && typeof req.body === "object") ? req.body : JSON.parse(rawBody || "{}");
     const { token, base } = await getPayPalAccessToken();
     const verifyRes = await fetch(`${base}/v1/notifications/verify-webhook-signature`, {
       method: "POST",
       headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
       body: JSON.stringify({
         auth_algo: req.headers["paypal-auth-algo"],
         cert_url: req.headers["paypal-cert-url"],
         transmission_id: req.headers["paypal-transmission-id"],
         transmission_sig: req.headers["paypal-transmission-sig"],
         transmission_time: req.headers["paypal-transmission-time"],
         webhook_id: process.env.PAYPAL_WEBHOOK_ID,
         webhook_event: event,
       }),
     });
     const verifyData = await verifyRes.json();
     if (verifyData.verification_status !== "SUCCESS") {
       console.log("ÃƒÆ’Ã‚Â¢Ãƒâ€šÃ‚ÂÃƒâ€¦Ã¢â‚¬â„¢ PayPal webhook FAILED verification", verifyData);
       return res.status(401).json({ error: "Invalid PayPal signature" });
     }
     console.log("ÃƒÆ’Ã‚Â¢Ãƒâ€¦Ã¢â‚¬Å“ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ PayPal VERIFIED:", event.event_type, event.id);
     const eventType = String(event.event_type || "");
     if (eventType === "PAYMENT.CAPTURE.COMPLETED" || eventType === "CHECKOUT.ORDER.COMPLETED" || eventType === "PAYMENT.SALE.COMPLETED") {
       const resource = event.resource || {};
       const pu = (Array.isArray(resource.purchase_units) && resource.purchase_units[0]) || {};
       const amountObj = resource.amount || pu.amount || {};
       const rawCustom = String(resource.custom_id || pu.custom_id || "");
       let meta = {};
       if (rawCustom.startsWith("{")) {
         try { meta = JSON.parse(rawCustom); } catch (_) {}
       } else if (rawCustom.includes("|")) {
         const [uid, businessId, planId, billingCycle] = rawCustom.split("|");
         meta = { uid, businessId, planId, billingCycle };
       }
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
     return res.status(200).json({ received: true, ignored: eventType });
   } catch (err) {
     console.error("PayPal webhook error:", err);
     return res.status(500).json({ error: String(err) });
   }
 });

app.post("/webhooks/flutterwave", async (req, res) => {
  try {
    const secretHash = process.env.FLW_SECRET_HASH || "";
    const signature = req.headers["verif-hash"] || "";
    if (!secretHash || !safeCompare(signature, secretHash)) return res.status(401).json({ error: "Invalid Flutterwave verif-hash" });
    const payload = req.body || {};
    const data = payload.data || {};
    if (payload.event === "charge.completed" && String(data.status).toLowerCase() === "successful") {
      const meta = data.meta || {};
      const result = await activateVerifiedSubscription({ eventId: `flw_${data.id || Date.now()}`, provider: "flutterwave", reference: data.tx_ref || data.id, uid: meta.uid || "", businessId: meta.businessId || "", planId: meta.planId || "business", billingCycle: meta.billingCycle || "monthly", amount: data.amount || 0, currency: data.currency || "USD", rawPayload: { event: payload.event, tx_ref: data.tx_ref } });
      return res.status(200).json({ received: true, ...result });
    }
    return res.status(200).json({ received: true, ignored: payload.event || "unknown" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});

// ===== TMG MTN MoMo Collections - Request-to-Pay + Status =====
async function getMomoToken() {
  const subKey = process.env.MOMO_SUBSCRIPTION_KEY || process.env.MOMO_PRIMARY_KEY || "";
  const apiUser = process.env.MOMO_API_USER || "";
  const apiKey = process.env.MOMO_API_KEY || "";
  if (!subKey || !apiUser || !apiKey) throw new Error("Missing MOMO_SUBSCRIPTION_KEY / MOMO_API_USER / MOMO_API_KEY in Render env");
  const basic = Buffer.from(`${apiUser}:${apiKey}`).toString("base64");
  const r = await fetch("https://sandbox.momodeveloper.mtn.com/collection/token/", {
    method: "POST",
    headers: { "Authorization": `Basic ${basic}`, "Ocp-Apim-Subscription-Key": subKey },
  });
  const t = await r.text();
  if (!r.ok) throw new Error(`MoMo token failed ${r.status}: ${t}`);
  return JSON.parse(t).access_token;
}
function momoEnv() {
  const e = (process.env.MOMO_TARGET_ENVIRONMENT || process.env.MOMO_ENVIRONMENT || process.env.MOMO_MODE || "sandbox").toLowerCase();
  if (e === "mtnuganda" || e === "mtn-uganda" || e === "production" || e === "live") return "mtnuganda";
  return "sandbox";
}
function momoBase() {
  return momoEnv() === "mtnuganda" ? "https://momodeveloper.mtn.com/collection" : "https://sandbox.momodeveloper.mtn.com/collection";
}
async function saveMomoPending(ref, data) {
  try {
    if (typeof db !== "undefined" && db && db.collection) {
      await db.collection("momo_pending").doc(ref).set({ ...data, createdAt: new Date().toISOString(), status: "PENDING" }, { merge: true });
    }
  } catch (e) { console.log("saveMomoPending warn:", e.message); }
}

app.post("/api/momo/request-to-pay", async (req, res) => {
  try {
    const { phone, amount, currency, uid, businessId, planId, billingCycle } = req.body || {};
    if (!phone || !amount) return res.status(400).json({ error: "Missing phone or amount" });
    let cleanPhone = String(phone).replace(/[^0-9]/g, "");
    if (cleanPhone.startsWith("0")) cleanPhone = "256" + cleanPhone.slice(1);
    if (cleanPhone.startsWith("+")) cleanPhone = cleanPhone.slice(1);
    const referenceId = (typeof crypto !== "undefined" && crypto.randomUUID) ? crypto.randomUUID() : `${Date.now()}-${Math.random()}`;
    const env = momoEnv();
    const cur = env === "mtnuganda" ? (currency || "UGX") : "EUR";
    const token = await getMomoToken();
    const subKey = process.env.MOMO_SUBSCRIPTION_KEY || process.env.MOMO_PRIMARY_KEY || "";
    const callbackHost = process.env.MOMO_CALLBACK_HOST || process.env.RENDER_EXTERNAL_URL || "tmg-render-backend.onrender.com";
    const r = await fetch(`${momoBase()}/v1_0/requesttopay`, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${token}`,
        "X-Reference-Id": referenceId,
        "X-Target-Environment": env,
        "Ocp-Apim-Subscription-Key": subKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount: String(amount),
        currency: cur,
        externalId: referenceId,
        payer: { partyIdType: "MSISDN", partyId: cleanPhone },
        payerMessage: "TMG Subscription Payment",
        payeeNote: `TMG ${planId || "business"} ${billingCycle || "monthly"}`,
      }),
    });
    const txt = await r.text();
    if (!r.ok && r.status !== 202) return res.status(r.status).json({ error: `MoMo request-to-pay failed: ${txt}` });
    await saveMomoPending(referenceId, { uid: uid || "", businessId: businessId || "", planId: planId || "business", billingCycle: billingCycle || "monthly", amount: Number(amount), currency: cur, phone: cleanPhone, referenceId });
    return res.json({ success: true, referenceId, status: "PENDING", message: "Check your phone and approve the MoMo prompt" });
  } catch (err) { console.log("momo rtp error", err); return res.status(500).json({ error: String(err.message || err) }); }
});

app.get("/api/momo/status/:referenceId", async (req, res) => {
  try {
    const referenceId = req.params.referenceId;
    const token = await getMomoToken();
    const subKey = process.env.MOMO_SUBSCRIPTION_KEY || process.env.MOMO_PRIMARY_KEY || "";
    const env = momoEnv();
    const r = await fetch(`${momoBase()}/v1_0/requesttopay/${referenceId}`, {
      headers: { "Authorization": `Bearer ${token}`, "X-Target-Environment": env, "Ocp-Apim-Subscription-Key": subKey },
    });
    const data = await r.json().catch(() => ({}));
    const status = String(data.status || "PENDING").toUpperCase();
    if (status === "SUCCESSFUL") {
      let pending = null;
      try {
        if (typeof db !== "undefined" && db && db.collection) {
          const snap = await db.collection("momo_pending").doc(referenceId).get();
          if (snap.exists) pending = snap.data();
        }
      } catch (_) {}
      if (pending && typeof activateVerifiedSubscription === "function") {
        const result = await activateVerifiedSubscription({
          eventId: `momo_${referenceId}`,
          provider: "mobile_money",
          reference: referenceId,
          uid: pending.uid || "",
          businessId: pending.businessId || "",
          planId: pending.planId || "business",
          billingCycle: pending.billingCycle || "monthly",
          amount: pending.amount || Number(data.amount || 0),
          currency: pending.currency || data.currency || "UGX",
          rawPayload: { transactionId: referenceId, network: "MOMO", momoStatus: data },
        });
        try { if (typeof db !== "undefined" && db.collection) await db.collection("momo_pending").doc(referenceId).set({ status: "SUCCESSFUL", activatedAt: new Date().toISOString() }, { merge: true }); } catch (_) {}
        return res.json({ success: true, status: "SUCCESSFUL", ...result });
      }
      return res.json({ success: true, status: "SUCCESSFUL", momo: data });
    }
    return res.json({ success: true, status, momo: data });
  } catch (err) { return res.status(500).json({ error: String(err.message || err) }); }
});
// ===== END TMG MoMo =====

app.post("/webhooks/momo", async (req, res) => {
  try {
    const secret = process.env.MOMO_WEBHOOK_SECRET || "";
    const sigHeader = req.headers["x-momo-signature"] || "";
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const expectedSig = crypto.createHmac("sha256", secret).update(rawBody, "utf8").digest("hex");
    if (!secret || !safeCompare(sigHeader, expectedSig)) return res.status(401).json({ error: "Invalid Mobile Money webhook signature" });
    const body = req.body || {};
    if (String(body.status).toUpperCase() === "SUCCESSFUL" || String(body.status).toUpperCase() === "COMPLETED") {
      const result = await activateVerifiedSubscription({ eventId: `momo_${body.transactionId || body.reference || Date.now()}`, provider: "mobile_money", reference: body.reference || body.transactionId, uid: body.uid || "", businessId: body.businessId || "", planId: body.planId || "business", billingCycle: body.billingCycle || "monthly", amount: body.amount || 0, currency: body.currency || "UGX", rawPayload: { transactionId: body.transactionId, network: body.network || "MOMO" } });
      return res.status(200).json({ received: true, ...result });
    }
    return res.status(200).json({ received: true, ignored: body.status || "PENDING" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});

app.post("/api/verify-domain", async (req, res) => {
  try {
    const { domain, expectedCname = "cname.tmg.global", expectedTxt } = req.body || {};
    if (!domain) return res.status(400).json({ error: "Missing domain" });
    let cnameVerified = false; let txtVerified = false;
    try { const cnames = await dns.resolveCname(domain); cnameVerified = cnames.some((c) => c.toLowerCase().includes(expectedCname.toLowerCase())); } catch (_) {}
    try { const txtRecords = await dns.resolveTxt(domain); const flat = txtRecords.map((chunks) => chunks.join("")); txtVerified = expectedTxt ? flat.some((t) => t.includes(expectedTxt)) : false; } catch (_) {}
    return res.status(200).json({ domain, cnameVerified, txtVerified, sslStatus: cnameVerified && txtVerified ? "ACTIVE_MANAGED_SSL" : "PENDING_DNS_PROPAGATION" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});

const { ALLOWED_AI_MODELS, DEFAULT_MODEL, validateModel, getModelForTask, getPublicRegistryMetadata } = require("./ai/model_registry");
const { validateAiPayload } = require("./ai/request_validator");

function createAiProxyHandler({
  authClient = admin.auth(),
  firestoreDb = db,
  fetchImpl = fetch,
  getApiKey = () => process.env.GEMINI_API_KEY || "",
} = {}) {
  return async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
      if (!idToken) {
        return res.status(401).json({ error: "Missing Firebase ID token" });
      }

      let decoded;
      try {
        decoded = await authClient.verifyIdToken(idToken, true);
      } catch (_) {
        return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
      }

      const {
        businessId,
        prompt,
        contents,
        systemInstruction = "",
        model = "gemini-2.5-flash",
      } = req.body || {};

      const cleanBizId = String(businessId || "").trim();
      if (!cleanBizId || !/^[A-Za-z0-9_-]{3,80}$/.test(cleanBizId)) {
        return res.status(400).json({ error: "Valid businessId is required" });
      }

      const modelCheck = validateModel(model || DEFAULT_MODEL);
      if (!modelCheck.ok) {
        return res.status(modelCheck.status).json({ ok: false, code: modelCheck.code, error: modelCheck.error });
      }
      const cleanModel = modelCheck.model;

      const payloadCheck = validateAiPayload({ prompt, contents, systemInstruction });
      if (!payloadCheck.ok) {
        return res.status(payloadCheck.status).json({
          ok: false,
          code: payloadCheck.code,
          error: payloadCheck.error,
        });
      }

      const tenantRef = firestoreDb.collection("businesses").doc(cleanBizId);
      const [tenantSnap, memberSnap] = await Promise.all([
        tenantRef.get(),
        tenantRef.collection("members").doc(String(decoded.uid)).get(),
      ]);

      if (!tenantSnap.exists) {
        return res.status(404).json({ ok: false, code: "AI_TENANT_NOT_FOUND", error: "Workspace not found" });
      }
      const tenantData = tenantSnap.data() || {};
      if (tenantData.isBlocked === true) {
        return res.status(403).json({ ok: false, code: "AI_TENANT_SUSPENDED", error: "Workspace is suspended" });
      }
      const memberData = memberSnap.exists ? (memberSnap.data() || {}) : null;
      const memberStatus = memberData ? String(memberData.status || "").trim().toLowerCase() : "";
      if (!memberData || memberStatus !== "active") {
        return res.status(403).json({ ok: false, code: "AI_MEMBERSHIP_INACTIVE", error: "Active tenant membership required for AI access" });
      }
      if (decoded && decoded.actorSession === true) {
        const claimBiz = String(decoded.businessId || "").trim();
        const claimDev = String(decoded.deviceId || "").trim();
        if (!claimBiz || claimBiz !== cleanBizId || !claimDev) {
          return res.status(403).json({ ok: false, code: "AI_ACTOR_CLAIM_MISMATCH", error: "Actor session tenant or device claim mismatch" });
        }
        const devSnap = await tenantRef.collection("trusted_devices").doc(claimDev).get();
        if (!devSnap.exists || (devSnap.data() || {}).revoked === true) {
          return res.status(403).json({ ok: false, code: "AI_DEVICE_REVOKED", error: "Actor device has been revoked or is not trusted" });
        }
      }
      const allowedMemberRoles = new Set(["OWNER", "BOSS", "MANAGER", "STAFF", "PERSONAL", "SUPERVISOR", "WORKER", "PARTNER", "SUPPLIER", "PLATFORM_ADMIN"]);
      const memberRole = String(memberData.role || "OWNER").trim().toUpperCase();
      if (!allowedMemberRoles.has(memberRole)) {
        return res.status(403).json({ ok: false, code: "AI_ROLE_FORBIDDEN", error: "Role not authorized for AI gateway access" });
      }
      if (tenantData.aiEnabled === false || tenantData.aiConsentGranted === false) {
        return res.status(403).json({ ok: false, code: "AI_CONSENT_DISABLED", error: "Workspace AI processing consent is disabled by administrator" });
      }

      const apiKey = String(getApiKey() || "").trim();
      if (!apiKey) {
        return res.status(503).json({ ok: false, code: "AI_PROVIDER_UNCONFIGURED", error: "GEMINI_API_KEY not configured on server" });
      }

      const planLower = String(tenantData.planName || "").toLowerCase();
      const dailyQuota = planLower.includes("enterprise") ? 1000 : 250;
      const todayKey = new Date().toISOString().slice(0, 10);
      const usageRef = tenantRef.collection("ai_usage").doc(todayKey);

      const quotaAllowed = await firestoreDb.runTransaction(async (tx) => {
        const usageSnap = await tx.get(usageRef);
        const currentCount = usageSnap.exists ? Number(usageSnap.data().requestCount || 0) : 0;
        if (currentCount >= dailyQuota) return false;
        tx.set(
          usageRef,
          {
            businessId: cleanBizId,
            date: todayKey,
            requestCount: currentCount + 1,
            acceptedRequests: (usageSnap.exists ? Number(usageSnap.data().acceptedRequests || currentCount) : 0) + 1,
            dailyQuota,
            lastActorUid: String(decoded.uid),
            updatedAtUtc: new Date().toISOString(),
          },
          { merge: true }
        );
        return true;
      });

      if (!quotaAllowed) {
        return res.status(429).json({ ok: false, code: "AI_QUOTA_EXCEEDED", error: "Daily tenant AI quota exceeded", dailyQuota });
      }

      const endpoint = `https://googleapis.com{encodeURIComponent(cleanModel)}:generateContent`;
      const payload = {
        contents: payloadCheck.upstreamContents,
        ...(payloadCheck.normalizedSystem
          ? { systemInstruction: { parts: [{ text: payloadCheck.normalizedSystem }] } }
          : {}),
        generationConfig: {
          temperature: 0.4,
          maxOutputTokens: 2048,
        },
      };

      const abortController = new AbortController();
      const timeoutHandle = setTimeout(() => abortController.abort(), 25000);
      let upstream;
      try {
        upstream = await fetchImpl(endpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": apiKey,
          },
          body: JSON.stringify(payload),
          signal: abortController.signal,
        });
      } catch (fetchErr) {
        if (typeof usageRef.set === "function") { await usageRef.set({ failedGenerations: admin.firestore.FieldValue.increment(1) }, { merge: true }).catch(() => {}); }
        const isTimeout = fetchErr && fetchErr.name === "AbortError";
        return res.status(isTimeout ? 504 : 502).json({
          ok: false,
          code: isTimeout ? "AI_UPSTREAM_TIMEOUT" : "AI_UPSTREAM_UNAVAILABLE",
          error: isTimeout ? "Upstream AI provider timed out" : "Upstream AI provider unavailable",
        });
      } finally {
        clearTimeout(timeoutHandle);
      }

      const data = await upstream.json();
      if (!upstream.ok) {
        if (typeof usageRef.set === "function") { await usageRef.set({ failedGenerations: admin.firestore.FieldValue.increment(1) }, { merge: true }).catch(() => {}); }
        return res.status(upstream.status).json({ ok: false, code: "AI_UPSTREAM_ERROR", error: data.error || "Upstream AI error" });
      }
      const reply = (data?.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("") || "").trim();
      if (!reply) {
        if (typeof usageRef.set === "function") { await usageRef.set({ failedGenerations: admin.firestore.FieldValue.increment(1) }, { merge: true }).catch(() => {}); }
        return res.status(502).json({
          ok: false,
          code: "AI_EMPTY_RESPONSE",
          error: "The AI service did not return a usable answer.",
        });
      }

      if (typeof usageRef.set === "function") { await usageRef.set({ successfulGenerations: admin.firestore.FieldValue.increment(1) }, { merge: true }).catch(() => {}); }
      await tenantRef.collection("security_events").doc().set({
        eventType: "AI_GATEWAY_GENERATE",
        businessId: cleanBizId,
        actorUid: String(decoded.uid),
        model: cleanModel,
        timestampUtc: new Date().toISOString(),
      });

      return res.status(200).json({
        ok: true,
        reply,
        source: "cloud",
        model: cleanModel,
        businessId: cleanBizId,
      });
    } catch (err) {
      return res.status(500).json({ error: String(err.message || err) });
    }
  };
}

app.get("/api/ai-proxy/status", (req, res) => {
  const configured = Boolean(String(process.env.GEMINI_API_KEY || "").trim());
  res.json({
    ok: true,
    geminiConfigured: configured,
    ...getPublicRegistryMetadata(),
  });
});
app.post("/api/ai-proxy", createAiProxyHandler());

// === SUPER ADMIN AUTONOMOUS AI SYSTEM AUDITOR ===
function createAdminAuditHandler({ authClient = admin.auth(), firestoreDb = db, fetchImpl = fetch, getApiKey = () => process.env.GEMINI_API_KEY || "" } = {}) { return async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    let decoded;
    try {
      decoded = await authClient.verifyIdToken(idToken, true);
    } catch (_) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }

    // Strict server-managed Super Admin authorization (custom claim OR explicit SUPER_ADMIN doc)
    const uid = String(decoded.uid || "").trim();
    const adminDoc = uid ? await firestoreDb.collection("platform_admins").doc(uid).get() : { exists: false };
    const adminData = adminDoc.exists ? (adminDoc.data() || {}) : {};
    const isSuperAdmin =
      decoded.superAdmin === true ||
      (adminDoc.exists && adminData.active === true && String(adminData.role || "").toUpperCase() === "SUPER_ADMIN");

    if (!isSuperAdmin) {
      return res.status(403).json({ error: "Platform Super Admin authorization required" });
    }

    // Validate & sanitize client-submitted telemetry (strict allowlist + 4KB cap)
    const rawDiag = req.body?.clientDiagnostics && typeof req.body.clientDiagnostics === "object"
      ? req.body.clientDiagnostics
      : {};
    const safeClientDiag = {
      appHealthy: Boolean(rawDiag.appHealthy),
      schemaVersion: Number(rawDiag.schemaVersion || 0),
      integrityIssuesCount: Number(rawDiag.integrityIssuesCount || 0),
      crashFreeUsersPercent: Number(rawDiag.crashFreeUsersPercent || 100),
      fatalEventsCount: Number(rawDiag.fatalEventsCount || 0),
      errorEventsCount: Number(rawDiag.errorEventsCount || 0),
      aiGatewayOnline: Boolean(rawDiag.aiGatewayOnline),
      totalBusinessesReported: Number(rawDiag.totalBusinesses || 0),
      recentErrorCodes: Array.isArray(rawDiag.recentErrors)
        ? rawDiag.recentErrors.slice(0, 8).map((x) => String(x || "").replace(/[^A-Za-z0-9_.:-]/g, "_").slice(0, 64))
        : [],
    };
    if (JSON.stringify(safeClientDiag).length > 4096) {
      return res.status(400).json({ error: "Diagnostic payload exceeds allowed size" });
    }

    // Authoritative backend evidence from Firestore & server environment
    const [pendingPesapalSnap, businessesSnap] = await Promise.all([
      firestoreDb.collection("pesapal_orders").where("status", "==", "PENDING").limit(25).get().catch(() => ({ size: -1 })),
      firestoreDb.collection("businesses").limit(100).get().catch(() => ({ size: -1, docs: [] })),
    ]);

    let suspendedCount = 0;
    if (Array.isArray(businessesSnap.docs)) {
      suspendedCount = businessesSnap.docs.filter((d) => (d.data() || {}).isBlocked === true).length;
    }

    const authoritativeSnapshot = {
      timestampUtc: new Date().toISOString(),
      configuredGateways: {
        geminiAi: Boolean((process.env.GEMINI_API_KEY || "").trim()),
        pesapal: Boolean((process.env.PESAPAL_CONSUMER_KEY || "").trim() && (process.env.PESAPAL_CONSUMER_SECRET || "").trim()),
        pesapalEnv: (process.env.PESAPAL_ENV || "live").trim(),
        paypal: Boolean((process.env.PAYPAL_CLIENT_ID || "").trim() && (process.env.PAYPAL_CLIENT_SECRET || "").trim()),
      },
      authoritativeFirestoreMetrics: {
        sampledBusinesses: businessesSnap.size,
        suspendedBusinesses: suspendedCount,
        pendingPesapalOrders: pendingPesapalSnap.size,
      },
      unverifiedClientReportedTelemetry: safeClientDiag,
    };

    const apiKey = String(getApiKey() || "").trim();
    if (!apiKey) {
      return res.status(503).json({
        status: "DEGRADED",
        error: "GEMINI_API_KEY not configured on Render",
        snapshot: authoritativeSnapshot,
      });
    }

    const auditPrompt = [
      "You are the TMG Enterprise Autonomous System Auditor reporting to the Platform Owner (Super Admin).",
      "Analyze this runtime telemetry snapshot. Distinguish authoritative backend evidence from client-reported telemetry.",
      "Output four structured sections:",
      "1. CRITICAL ISSUES (anything broken, unconfigured, or blocking revenue/users)",
      "2. WARNINGS & PERFORMANCE (stuck pending orders, integrity notices, or latency risks)",
      "3. GATEWAY & SYNC HEALTH (status of Gemini AI, Pesapal, PayPal, and Firestore)",
      "4. RECOMMENDED ACTIONS (exact operational steps for the owner)",
      "STRICT RULE: Base every finding strictly on the JSON evidence below. Never invent errors or numbers.",
      "",
      "EVIDENCE JSON:",
      JSON.stringify(authoritativeSnapshot, null, 2),
    ].join("\n");

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 25000);
    let geminiResp;
    try {
      geminiResp = await fetchImpl(`https://googleapis.com{encodeURIComponent(getModelForTask("audit"))}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: JSON.stringify({
          contents: [{ role: "user", parts: [{ text: auditPrompt }] }],
          generationConfig: { temperature: 0.2, maxOutputTokens: 1500 },
        }),
        signal: controller.signal,
      });
    } finally {
      clearTimeout(timer);
    }

    if (!geminiResp.ok) {
      return res.status(502).json({
        status: "FAILED",
        error: `Upstream Gemini audit provider error (HTTP ${geminiResp.status})`,
        snapshot: authoritativeSnapshot,
      });
    }

    const geminiData = await geminiResp.json();
    const aiReport = String(
      geminiData?.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("") || ""
    ).trim();

    if (!aiReport) {
      return res.status(502).json({
        status: "FAILED",
        error: "Gemini audit provider returned an empty report",
        snapshot: authoritativeSnapshot,
      });
    }

    return res.status(200).json({
      status: "OK",
      snapshot: authoritativeSnapshot,
      aiReport,
    });
  } catch (err) {
    const isTimeout = err && err.name === "AbortError";
    return res.status(isTimeout ? 504 : 500).json({
      status: "FAILED",
      error: isTimeout ? "AI audit provider timed out" : "Internal audit execution error",
    });
  }
}; }
app.post("/api/admin/ai-system-audit", createAdminAuditHandler());

// === SUPER ADMIN PROVIDER-VERIFIED SUBSCRIPTION PAYMENT ACTIVATION ===

async function defaultVerifyProviderEvidence({ firestoreDb, provider, providerReference, paymentId }) {
  const cleanProvider = String(provider || "").trim().toLowerCase();
  const cleanRef = String(providerReference || "").trim();
  if (!cleanProvider || !cleanRef) {
    return { verified: false, reason: "Missing provider or providerReference" };
  }
  const candidates = [
    `${cleanProvider}_${cleanRef}`,
    cleanRef,
    `${cleanProvider}_${paymentId}`,
  ];
  for (const docId of candidates) {
    const snap = await firestoreDb.collection("payment_webhooks").doc(docId).get();
    if (!snap.exists) continue;
    const w = snap.data() || {};
    // BILL-001: Never default missing status, provider, reference, amount, currency, or uid
    const wStatus = String(w.status || "").trim().toUpperCase();
    const wProvider = String(w.provider || "").trim().toLowerCase();
    const wReference = String(w.reference || "").trim();
    const wCurrency = String(w.currency || "").trim().toUpperCase();
    const wUid = String(w.uid || "").trim();
    const wAmount = Number(w.amount);
    const consumedBy = String(w.consumedByPaymentId || "").trim();

    if (!wStatus || !wProvider || !wReference || !wCurrency || !wUid || !Number.isFinite(wAmount) || wAmount <= 0) {
      return { verified: false, reason: "Incomplete provider settlement record (missing status, reference, amount, currency, or uid)" };
    }
    if (!["VERIFIED", "SUCCEEDED", "COMPLETED", "CAPTURED"].includes(wStatus)) {
      return { verified: false, reason: `Provider transaction status is not settled (${wStatus})` };
    }
    if (wProvider !== cleanProvider || wReference !== cleanRef) {
      return { verified: false, reason: "Provider or transaction reference does not match verified settlement record" };
    }
    if (consumedBy && consumedBy !== paymentId) {
      return { verified: false, reason: "Provider settlement evidence has already been consumed by another payment" };
    }
    return {
      verified: true,
      eventId: docId,
      provider: wProvider,
      reference: wReference,
      amount: wAmount,
      currency: wCurrency,
      uid: wUid,
    };
  }
  return { verified: false, reason: "No verified provider webhook or settlement confirmation found for reference" };
}

function createAdminPaymentVerifyHandler({
  authClient = admin.auth(),
  firestoreDb = db,
  verifyProviderEvidence = defaultVerifyProviderEvidence,
} = {}) {
  return async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
      if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

      let decoded;
      try {
        decoded = await authClient.verifyIdToken(idToken, true);
      } catch (_) {
        return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
      }

      const adminUid = String(decoded.uid || "").trim();
      const adminDoc = adminUid ? await firestoreDb.collection("platform_admins").doc(adminUid).get() : { exists: false };
      const adminData = adminDoc.exists ? (adminDoc.data() || {}) : {};
      const isSuperAdmin =
        decoded.superAdmin === true ||
        (adminDoc.exists && adminData.active === true && String(adminData.role || "").toUpperCase() === "SUPER_ADMIN");

      if (!isSuperAdmin) {
        return res.status(403).json({ error: "Platform Super Admin authorization required" });
      }

      const body = req.body && typeof req.body === "object" ? req.body : {};
      const paymentId = String(body.paymentId || "").trim();
      const providerReference = String(body.providerReference || "").trim();
      if (!paymentId) return res.status(400).json({ error: "paymentId is required" });
      if (!providerReference) {
        return res.status(400).json({ error: "Trusted payment-provider reference is required before activation" });
      }

      const payRef = firestoreDb.collection("payments").doc(paymentId);
      const paySnap = await payRef.get();
      if (!paySnap.exists) {
        return res.status(404).json({ error: "Payment intent record not found" });
      }
      const payData = paySnap.data() || {};
      const currentStatus = String(payData.status || "").toUpperCase();
      if (currentStatus === "VERIFIED" || currentStatus === "ACTIVE") {
        return res.status(409).json({ error: "Payment intent already verified (idempotency guard)" });
      }
      if (currentStatus === "REJECTED") {
        return res.status(409).json({ error: "Rejected payment intent cannot be activated" });
      }

      const provider = String(payData.provider || "").trim().toLowerCase();
      const targetUid = String(payData.uid || "").trim();
      const businessId = String(payData.businessId || "").trim();
      const targetPlanId = String(payData.planId || "").trim().toLowerCase();
      const rawCycle = String(payData.billingCycle || "").trim().toLowerCase();
      const expectedCurrency = String(payData.currency || "").trim().toUpperCase();

      if (!provider || !targetUid) {
        return res.status(400).json({ error: "Payment record is missing provider or customer UID" });
      }
      if (rawCycle !== "monthly" && rawCycle !== "yearly") {
        return res.status(400).json({ error: `Unsupported billing cycle: ${rawCycle || "missing"}` });
      }
      const billingCycle = rawCycle;

      // BILL-002: Reject unsupported currencies before pricing calculation
      const fxRate = SUPPORTED_BILLING_FX_PER_USD[expectedCurrency];
      if (!fxRate || fxRate <= 0) {
        return res.status(400).json({ error: `Unsupported payment currency: ${expectedCurrency || "missing"}` });
      }

      // BILL-003: Reject unknown or disabled plans instead of falling back to another paid plan
      const planDoc = targetPlanId ? await firestoreDb.collection("tmg_plans").doc(targetPlanId).get() : { exists: false };
      const planData = planDoc.exists ? (planDoc.data() || {}) : {};
      const knownCanonical = Object.prototype.hasOwnProperty.call(CANONICAL_PLAN_PRICING_USD, targetPlanId);
      if (!planDoc.exists && !knownCanonical) {
        return res.status(400).json({ error: `Unknown subscription plan: ${targetPlanId || "missing"}` });
      }
      if (planData.isEnabled === false || planData.isArchived === true) {
        return res.status(400).json({ error: `Subscription plan ${targetPlanId} is disabled or archived` });
      }

      // 1. Independently verify payment with trusted provider evidence
      const evidence = await verifyProviderEvidence({
        firestoreDb,
        provider,
        providerReference,
        paymentId,
      });
      if (!evidence || evidence.verified !== true) {
        return res.status(400).json({
          error: (evidence && evidence.reason) || "Payment provider confirmation could not be verified",
        });
      }
      if (evidence.provider !== provider) {
        return res.status(400).json({ error: "Payment provider mismatch against verified provider record" });
      }
      if (evidence.currency !== expectedCurrency) {
        return res.status(400).json({ error: `Currency mismatch: expected ${expectedCurrency}, provider settled ${evidence.currency}` });
      }
      if (evidence.uid !== targetUid) {
        return res.status(400).json({ error: "Customer UID mismatch against verified provider record" });
      }

      // 2. Validate settled amount against authoritative server-side plan pricing in the settled currency
      const fallbackPlan = CANONICAL_PLAN_PRICING_USD[targetPlanId] || {};
      const canonicalPriceUsd = Number(
        billingCycle === "yearly"
          ? (planData.yearlyUsd ?? fallbackPlan.yearly ?? 0)
          : (planData.monthlyUsd ?? fallbackPlan.monthly ?? 0)
      );
      if (!Number.isFinite(canonicalPriceUsd) || canonicalPriceUsd <= 0) {
        return res.status(400).json({ error: `No valid server price configured for plan ${targetPlanId} (${billingCycle})` });
      }
      const requiredCanonicalAmount = Number((canonicalPriceUsd * fxRate).toFixed(2));
      const settledAmount = Number(evidence.amount || 0);
      if (settledAmount + 0.01 < requiredCanonicalAmount) {
        return res.status(400).json({
          error: `Settled amount (${settledAmount} ${expectedCurrency}) is below authoritative ${targetPlanId} ${billingCycle} price (${requiredCanonicalAmount} ${expectedCurrency})`,
        });
      }

      // 3. Atomic multi-document Firestore transaction (prevents partial writes & concurrent double-activation)
      const eventId = String(evidence.eventId || `${provider}_${providerReference}`);
      const webhookRef = firestoreDb.collection("payment_webhooks").doc(eventId);
      const userRef = firestoreDb.collection("users").doc(targetUid);
      const subRef = firestoreDb.collection("subscriptions").doc(targetUid);
      const auditRef = firestoreDb.collection("audit_logs").doc();
      const nowIso = new Date().toISOString();
      const days = billingCycle === "yearly" ? 365 : 30;
      const expiresIso = new Date(Date.now() + days * 86400 * 1000).toISOString();

      const txResult = await firestoreDb.runTransaction(async (tx) => {
        const [freshPay, freshWebhook, freshUser] = await Promise.all([
          tx.get(payRef),
          tx.get(webhookRef),
          tx.get(userRef),
        ]);
        if (!freshUser.exists) {
          return { missingCustomer: true };
        }
        const freshPayStatus = freshPay.exists ? String((freshPay.data() || {}).status || "").toUpperCase() : "";
        if (freshPayStatus === "VERIFIED" || freshPayStatus === "ACTIVE") {
          return { conflict: true };
        }
        if (freshWebhook.exists && String((freshWebhook.data() || {}).consumedByPaymentId || "").trim() !== "") {
          return { conflict: true };
        }

        tx.set(webhookRef, {
          eventId,
          provider,
          reference: providerReference,
          uid: targetUid,
          businessId,
          planId: targetPlanId,
          amount: settledAmount,
          currency: expectedCurrency,
          status: "VERIFIED",
          consumedByPaymentId: paymentId,
          verifiedByAdminUid: adminUid,
          processedAtUtc: nowIso,
        }, { merge: true });

        tx.set(payRef, {
          status: "VERIFIED",
          providerReference,
          settledAmount,
          currency: expectedCurrency,
          verifiedByUid: adminUid,
          verifiedByEmail: String(decoded.email || ""),
          verifiedAtUtc: nowIso,
          expiresAtUtc: expiresIso,
        }, { merge: true });

        tx.set(userRef, {
          subscriptionPlanId: targetPlanId,
          status: "ACTIVE",
          subscriptionUpdatedAtUtc: nowIso,
          subscriptionExpiresAtUtc: expiresIso,
        }, { merge: true });

        if (businessId) {
          tx.set(firestoreDb.collection("businesses").doc(businessId), {
            planName: targetPlanId.charAt(0).toUpperCase() + targetPlanId.slice(1),
            trialEndsAt: expiresIso,
            isBlocked: false,
          }, { merge: true });
        }

        tx.set(subRef, {
          uid: targetUid,
          businessId,
          planId: targetPlanId,
          billingCycle,
          provider,
          paymentId,
          providerReference,
          status: "ACTIVE",
          activatedAtUtc: nowIso,
          expiresAtUtc: expiresIso,
        }, { merge: true });

        tx.set(auditRef, {
          action: "SUBSCRIPTION_VERIFIED_BY_SUPER_ADMIN",
          paymentId,
          provider,
          providerReference,
          targetUid,
          businessId,
          planId: targetPlanId,
          settledAmount,
          currency: expectedCurrency,
          verifiedByUid: adminUid,
          timestampUtc: nowIso,
        });

        return { conflict: false, missingCustomer: false, expiresAtUtc: expiresIso };
      });

      if (txResult.missingCustomer) {
        return res.status(404).json({ error: "Target customer user record does not exist" });
      }
      if (txResult.conflict) {
        return res.status(409).json({ error: "Payment intent or provider settlement already processed (concurrent idempotency guard)" });
      }

      return res.status(200).json({
        status: "VERIFIED",
        paymentId,
        planId: targetPlanId,
        expiresAtUtc: txResult.expiresAtUtc,
      });
    } catch (err) {
      return res.status(500).json({ error: "Server payment verification failed" });
    }
  };
}
app.post("/api/admin/subscriptions/verify-payment", createAdminPaymentVerifyHandler());

// === SERVER-ISSUED RSA-SHA256 SIGNED OFFLINE WORKSPACE LICENSE ===
function createLicenseIssueHandler({
  authClient = admin.auth(),
  firestoreDb = db,
  getPrivateKey = () => (process.env.TMG_LICENSE_RSA_PRIVATE_KEY || "").replace(/\\n/g, "\n").trim(),
} = {}) {
  return async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
      if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

      let decoded;
      try {
        decoded = await authClient.verifyIdToken(idToken, true);
      } catch (_) {
        return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
      }
      if (!decoded.email_verified) {
        return res.status(403).json({ error: "Verified email identity required to issue workspace license" });
      }

      const businessId = String((req.body || {}).businessId || "").trim();
      if (!businessId) return res.status(400).json({ error: "businessId is required" });

      const uid = String(decoded.uid || "").trim();
      const tenantRef = firestoreDb.collection("businesses").doc(businessId);
      const subRef = firestoreDb.collection("subscriptions").doc(uid);
      const [tenantSnap, memberSnap, subSnap] = await Promise.all([
        tenantRef.get(),
        tenantRef.collection("members").doc(uid).get(),
        subRef.get(),
      ]);

      if (!tenantSnap.exists) return res.status(404).json({ error: "Workspace not found" });
      const tenantData = tenantSnap.data() || {};
      if (tenantData.isBlocked === true) {
        return res.status(403).json({ error: "Workspace is suspended" });
      }
      if (!memberSnap.exists || String((memberSnap.data() || {}).status || "active").toLowerCase() !== "active") {
        return res.status(403).json({ error: "Active tenant membership required" });
      }

      const subData = subSnap.exists ? (subSnap.data() || {}) : {};
      const subStatus = String(subData.status || tenantData.lifecycleState || "").toLowerCase();
      if (subStatus === "suspended" || subStatus === "cancelled" || subStatus === "expired") {
        return res.status(403).json({ error: "Authoritative subscription is inactive or expired" });
      }

      const planId = String(subData.planId || tenantData.planId || "").trim().toLowerCase();
      const validPlans = ["free", "trial", "starter", "personal", "business", "enterprise"];
      if (!validPlans.includes(planId)) {
        return res.status(403).json({ error: "No valid subscription plan found for workspace" });
      }

      const rawExpiry = subData.expiresAt || tenantData.trialEndsAt;
      let validUntilMs = NaN;
      if (rawExpiry && typeof rawExpiry._seconds === "number") {
        validUntilMs = rawExpiry._seconds * 1000;
      } else if (typeof rawExpiry === "string" && rawExpiry.trim()) {
        validUntilMs = Date.parse(rawExpiry);
      }

      const now = new Date();
      if (planId !== "free" && (!Number.isFinite(validUntilMs) || validUntilMs <= now.getTime())) {
        return res.status(403).json({ error: "Subscription or trial has expired; renewal required" });
      }

      const privateKeyPem = getPrivateKey();
      if (!privateKeyPem) {
        return res.status(503).json({ error: "License signing key not configured on server" });
      }

      const expiresAtUtc = planId === "free"
        ? new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000).toISOString()
        : new Date(validUntilMs).toISOString();
      const issuedAtUtc = now.toISOString();
      const offlineGraceDays = 7;
      const maxMonthlyReceipts = planId === "free" ? 30 : 999999;
      const licenseId = `lic_${businessId}_${Date.now()}`;

      const canonical = `${licenseId}|${businessId}|${uid}|${planId}|${issuedAtUtc}|${expiresAtUtc}|${offlineGraceDays}|${maxMonthlyReceipts}`;
      const signatureBase64 = crypto
        .sign("sha256", Buffer.from(canonical, "utf8"), privateKeyPem)
        .toString("base64");

      return res.status(200).json({
        licenseId,
        tenantId: businessId,
        uid,
        planId,
        issuedAtUtc,
        expiresAtUtc,
        offlineGraceDays,
        maxMonthlyReceipts,
        signatureBase64,
      });
    } catch (err) {
      return res.status(500).json({ error: "Unable to issue workspace license" });
    }
  };
}
app.post("/provisionTenantOwner", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Missing Bearer token" });
    }
    const idToken = authHeader.slice(7).trim();
    if (!idToken) {
      return res.status(401).json({ error: "Empty Bearer token" });
    }
    if (!admin.apps.length) {
      return res.status(503).json({ error: "Firebase Admin SDK not initialized" });
    }
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    if (!decoded || !decoded.uid) {
      return res.status(401).json({ error: "Invalid Firebase ID token" });
    }
    if (decoded.email_verified !== true) {
      return res.status(403).json({ error: "Verified email identity required" });
    }

    const body = req.body || {};
    const businessId = String(body.businessId || "").trim();
    const displayName = String(body.displayName || "").trim();
    if (!/^[a-zA-Z0-9_-]{4,128}$/.test(businessId)) {
      return res.status(400).json({ error: "A valid businessId is required" });
    }
    if (!displayName) {
      return res.status(400).json({ error: "A valid tenant displayName is required" });
    }

    const uid = String(decoded.uid);
    const tenantRef = db.collection("businesses").doc(businessId);
    const memberRef = tenantRef.collection("members").doc(uid);
    const auditRef = tenantRef.collection("audit_logs").doc();

    const ownerPermissions = [
      "tenant.read",
      "tenant.update",
      "tenant.members.read",
      "tenant.members.write",
      "billing.manage",
      "ai.use",
    ];

    const txOutcome = await db.runTransaction(async (tx) => {
      const tenantSnap = await tx.get(tenantRef);
      if (tenantSnap.exists) {
        const existing = tenantSnap.data() || {};
        if (String(existing.ownerUid || "") === uid) {
          return { status: 200, alreadyOwned: true };
        }
        return { status: 409, conflict: true };
      }

      const nowIso = new Date().toISOString();
      tx.create(tenantRef, {
        id: businessId,
        ownerUid: uid,
        ownerEmail: decoded.email || "",
        displayName,
        phone: String(body.phone || "").trim(),
        planName: "FREE", // Server-assigned; upgrades require verified billing webhook
        currencyCode: String(body.currencyCode || "USD").trim(),
        countryCode: String(body.countryCode || "US").trim(),
        isPersonal: body.isPersonal === true,
        isBlocked: false,
        createdAt: nowIso,
        updatedAt: nowIso,
      });

      tx.set(memberRef, {
        uid,
        email: decoded.email || "",
        role: "OWNER",
        status: "ACTIVE",
        permissions: ownerPermissions,
        joinedAt: nowIso,
      });

      tx.create(auditRef, {
        action: "TENANT_OWNER_PROVISIONED",
        actorUid: uid,
        tenantId: businessId,
        timestamp: nowIso,
      });

      return { status: 201, created: true };
    });

    if (txOutcome.conflict) {
      return res.status(409).json({
        error: "Tenant already exists; existing ownership requires a reviewed recovery path",
      });
    }

    return res.status(txOutcome.status).json({
      ok: true,
      businessId,
      ownerUid: uid,
      idempotent: txOutcome.alreadyOwned === true,
    });
  } catch (err) {
    console.error("POST /provisionTenantOwner failed:", err);
    return res.status(500).json({ error: "Unable to provision tenant owner" });
  }
});

app.get("/api/my-tenants", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Missing Bearer token" });
    }
    const idToken = authHeader.slice(7).trim();
    if (!idToken) {
      return res.status(401).json({ error: "Empty Bearer token" });
    }
    if (!admin.apps.length) {
      return res.status(503).json({ error: "Firebase Admin SDK not initialized" });
    }
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    if (!decoded || !decoded.uid) {
      return res.status(401).json({ error: "Invalid Firebase ID token" });
    }
    if (decoded.email_verified !== true) {
      return res.status(403).json({ error: "Email verification required" });
    }

    const uid = String(decoded.uid);
    const tenantsMap = new Map();

    // 1. Direct owner match on businesses collection
    const ownedSnap = await db
      .collection("businesses")
      .where("ownerUid", "==", uid)
      .get();

    ownedSnap.forEach((doc) => {
      const data = doc.data() || {};
      if (data.isBlocked !== true) {
        tenantsMap.set(doc.id, {
          id: doc.id,
          businessName: data.displayName || data.businessName || doc.id,
          planName: data.planName || "FREE",
          currencyCode: data.currencyCode || "USD",
          countryCode: data.countryCode || "US",
          isPersonal: data.isPersonal === true,
          role: "OWNER",
        });
      }
    });

    // 2. Member subcollection match across businesses
    const memberSnap = await db
      .collectionGroup("members")
      .where("uid", "==", uid)
      .get();

    for (const mDoc of memberSnap.docs) {
      const bizRef = mDoc.ref.parent.parent;
      if (!bizRef || tenantsMap.has(bizRef.id)) continue;
      const bSnap = await bizRef.get();
      if (!bSnap.exists) continue;
      const bData = bSnap.data() || {};
      if (bData.isBlocked === true) continue;
      const mData = mDoc.data() || {};
      if (mData.status && mData.status !== "ACTIVE") continue;

      tenantsMap.set(bizRef.id, {
        id: bizRef.id,
        businessName: bData.displayName || bData.businessName || bizRef.id,
        planName: bData.planName || "FREE",
        currencyCode: bData.currencyCode || "USD",
        countryCode: bData.countryCode || "US",
        isPersonal: bData.isPersonal === true,
        role: mData.role || "MEMBER",
      });
    }

    return res.status(200).json({
      ok: true,
      uid,
      tenants: Array.from(tenantsMap.values()),
    });
  } catch (err) {
    console.error("GET /api/my-tenants failed:", err);
    return res.status(500).json({ error: "Failed to retrieve authorized tenants" });
  }
});

app.post("/api/licenses/issue", createLicenseIssueHandler());


// ==============================================================================
// PHASE 4A & 4B: RENDER BACKEND FCM PUSH WORKER, PAYOUTS & ESCROW WEBHOOKS
// ==============================================================================

function safeCompare(a, b) {
  const sa = String(a || "");
  const sb = String(b || "");
  if (sa.length !== sb.length) return false;
  try {
    return crypto.timingSafeEqual(Buffer.from(sa, "utf8"), Buffer.from(sb, "utf8"));
  } catch (_) {
    return false;
  }
}

async function verifyRenderBearerUser(req) {
  const authHeader = String(req.headers.authorization || "");
  if (!authHeader.startsWith("Bearer ")) return null;
  const idToken = authHeader.slice(7).trim();
  if (!idToken) return null;
  try {
    return await admin.auth().verifyIdToken(idToken);
  } catch (_) {
    return null;
  }
}

async function sendRenderFcmToTokens(tokens, notification, data = {}) {
  const uniqueTokens = Array.from(new Set((tokens || []).filter((t) => typeof t === "string" && t.length > 10)));
  if (!uniqueTokens.length) return { sent: 0, failed: 0 };
  const stringData = Object.fromEntries(
    Object.entries(data).map(([k, v]) => [String(k), String(v ?? "")])
  );
  const resp = await admin.messaging().sendEachForMulticast({
    tokens: uniqueTokens,
    notification,
    data: stringData,
    android: { priority: "high", notification: { channelId: "tmg_partner_alerts", sound: "default" } },
    apns: { payload: { aps: { sound: "default", badge: 1 } } },
  });
  return { sent: resp.successCount, failed: resp.failureCount };
}

async function collectRenderPartnerTokens(partnerId) {
  if (!partnerId) return [];
  const snap = await db.collection("partner_fcm_tokens").where("partnerId", "==", String(partnerId)).get();
  return snap.docs.map((d) => d.data().token).filter(Boolean);
}

async function collectRenderBusinessTokens(businessId) {
  if (!businessId) return [];
  const snap = await db.collection("business_fcm_tokens").where("businessId", "==", String(businessId)).get();
  return snap.docs.map((d) => d.data().token).filter(Boolean);
}

/**
 * Phase 4A: Authenticated Server-Side Partner Cash Disbursement Endpoint
 */
app.post("/executePartnerPayout", async (req, res) => {
  try {
    const caller = await verifyRenderBearerUser(req);
    if (!caller) return res.status(401).json({ ok: false, error: "Unauthorized Firebase bearer token" });

    const callerDoc = await db.collection("users").doc(String(caller.uid)).get();
    const callerData = callerDoc.exists ? (callerDoc.data() || {}) : {};
    const callerRole = String(callerData.role || caller.role || "").toUpperCase();
    const isAuthorizedAdmin =
      caller.admin === true ||
      ["BOSS", "ADMIN", "SUPER_ADMIN", "OWNER", "FINANCE_ADMIN"].includes(callerRole);
    if (!isAuthorizedAdmin) {
      return res.status(403).json({ ok: false, error: "Forbidden: Admin or Boss role required to disburse payouts" });
    }

    const { requestId, partnerId, amount, currencyCode, payoutMethod, payoutAccount, rail } = req.body || {};
    if (!requestId || !partnerId || Number(amount || 0) <= 0) {
      return res.status(400).json({ ok: false, error: "Missing requestId, partnerId, or positive amount" });
    }

    const execRef = db.collection("partner_payout_executions").doc(String(requestId));
    const withdrawalRef = db.collection("partner_withdrawals").doc(String(requestId));

    const existing = await execRef.get();
    if (existing.exists && existing.data().status === "PAID") {
      return res.status(200).json({ ok: true, idempotent: true, ...existing.data() });
    }

    const selectedRail = String(rail || "STRIPE_CONNECT").toUpperCase();
    const providerRef = `${selectedRail}_${Date.now()}_${crypto.randomBytes(3).toString("hex").toUpperCase()}`;
    const nowIso = new Date().toISOString();

    if (selectedRail === "STRIPE_CONNECT" && process.env.STRIPE_SECRET_KEY) {
      const stripeResp = await fetch("https://api.stripe.com/v1/transfers", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${process.env.STRIPE_SECRET_KEY}`,
          "Content-Type": "application/x-www-form-urlencoded",
          "Idempotency-Key": `payout_${requestId}`,
        },
        body: new URLSearchParams({
          amount: String(Math.round(Number(amount) * 100)),
          currency: String(currencyCode || "qar").toLowerCase(),
          destination: String(payoutAccount),
          description: `TMG Partner Payout ${requestId}`,
        }),
      });
      const stripeData = await stripeResp.json();
      if (!stripeResp.ok) {
        return res.status(502).json({ ok: false, error: (stripeData.error && stripeData.error.message) || "Stripe transfer failed" });
      }
    }

    const receipt = {
      requestId: String(requestId),
      partnerId: String(partnerId),
      amount: Number(amount),
      currencyCode: String(currencyCode || "QAR").toUpperCase(),
      payoutMethod: String(payoutMethod || "BANK_IBAN"),
      rail: selectedRail,
      referenceCode: providerRef,
      status: "PAID",
      executedByUid: caller.uid,
      settledAtUtc: nowIso,
    };

    await db.runTransaction(async (tx) => {
      tx.set(execRef, receipt, { merge: true });
      tx.set(withdrawalRef, {
        status: "paid",
        referenceCode: providerRef,
        settledAtUtc: nowIso,
      }, { merge: true });
    });

    return res.status(200).json({ ok: true, ...receipt });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err.message || err) });
  }
});

/**
 * Phase 4B-1: Create Live Escrow / Wallet Deposit Checkout Session (Tap / MyFatoorah / Stripe)
 */
app.post("/createEscrowDepositSession", async (req, res) => {
  try {
    const caller = await verifyRenderBearerUser(req);
    if (!caller) return res.status(401).json({ ok: false, error: "Unauthorized Firebase bearer token" });

    const { businessId, jobId, amount, currencyCode, gateway, returnUrl, customerEmail } = req.body || {};
    const numericAmount = Number(amount || 0);
    if (!businessId || numericAmount <= 0) {
      return res.status(400).json({ ok: false, error: "businessId and positive amount are required" });
    }

    const provider = String(gateway || "TAP").toUpperCase();
    const currency = String(currencyCode || "QAR").toUpperCase();
    const sessionId = `DEP_${provider}_${Date.now()}_${crypto.randomBytes(3).toString("hex").toUpperCase()}`;
    const callbackUrl = String(returnUrl || "https://tmgbusinessconsulting.com");
    let checkoutUrl = `${callbackUrl}?session_id=${encodeURIComponent(sessionId)}&provider=${provider}&status=pending`;

    if (provider === "PESAPAL" && process.env.PESAPAL_CONSUMER_KEY && process.env.PESAPAL_CONSUMER_SECRET) {
      const pspToken = await getPesapalToken();
      if (pspToken) {
        const pspBase = getPesapalBaseUrl();
        const ipnResp = await fetch(`${pspBase}/URLSetup/RegisterIPN`, {
          method: "POST",
          headers: { Authorization: `Bearer ${pspToken}`, "Content-Type": "application/json", Accept: "application/json" },
          body: JSON.stringify({ url: "https://tmg-render-backend.onrender.com/webhooks/pesapal", ipn_notification_type: "POST" }),
        });
        const ipnJson = await ipnResp.json();
        const pspSupported = new Set(["UGX", "KES", "TZS", "RWF", "USD", "GBP", "EUR"]);
        const chargeCurrency = pspSupported.has(currency) ? currency : "USD";
        const chargeAmount = chargeCurrency === currency ? numericAmount : Number((numericAmount / 3.64).toFixed(2));
        if (ipnJson.ipn_id) {
          const pspOrderResp = await fetch(`${pspBase}/Transactions/SubmitOrderRequest`, {
            method: "POST",
            headers: { Authorization: `Bearer ${pspToken}`, "Content-Type": "application/json", Accept: "application/json" },
            body: JSON.stringify({
              id: sessionId,
              currency: chargeCurrency,
              amount: chargeAmount,
              description: `TMG Escrow Deposit (${sessionId})`,
              callback_url: callbackUrl,
              notification_id: ipnJson.ipn_id,
              billing_address: {
                email_address: customerEmail || caller.email || "finance@tmgbusinessconsulting.com",
                first_name: "TMG Business",
              },
            }),
          });
          const pspOrderData = await pspOrderResp.json();
          if (pspOrderResp.ok && pspOrderData.redirect_url) {
            checkoutUrl = pspOrderData.redirect_url;
          }
        }
      }
    }

    if (provider === "TAP" && process.env.TAP_SECRET_KEY) {
      const tapResp = await fetch("https://api.tap.company/v2/charges", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${process.env.TAP_SECRET_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          amount: numericAmount,
          currency,
          customer: { email: customerEmail || caller.email || "finance@tmgbusinessconsulting.com" },
          metadata: { sessionId, businessId, jobId: jobId || "" },
          redirect: { url: callbackUrl },
          post: { url: process.env.ESCROW_WEBHOOK_URL || "https://tmg-render-backend.onrender.com/escrowDepositWebhook" },
        }),
      });
      const tapData = await tapResp.json();
      if (tapResp.ok && tapData.transaction && tapData.transaction.url) {
        checkoutUrl = tapData.transaction.url;
      }
    }

    if (provider === "MYFATOORAH" && process.env.MYFATOORAH_API_KEY) {
      const mfBase = process.env.MYFATOORAH_BASE_URL || "https://api.myfatoorah.com";
      const mfResp = await fetch(`${mfBase}/v2/SendPayment`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${process.env.MYFATOORAH_API_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          NotificationOption: "LNK",
          InvoiceValue: numericAmount,
          DisplayCurrencyIso: currency,
          CustomerEmail: customerEmail || caller.email || "finance@tmgbusinessconsulting.com",
          CallBackUrl: callbackUrl,
          ErrorUrl: callbackUrl,
          CustomerReference: sessionId,
          UserDefinedField: JSON.stringify({ sessionId, businessId, jobId: jobId || "" }),
        }),
      });
      const mfData = await mfResp.json();
      if (mfResp.ok && mfData.Data && mfData.Data.InvoiceURL) {
        checkoutUrl = mfData.Data.InvoiceURL;
      }
    }

    await db.collection("escrow_deposit_sessions").doc(sessionId).set({
      sessionId,
      businessId: String(businessId),
      jobId: String(jobId || ""),
      amount: numericAmount,
      currencyCode: currency,
      gateway: provider,
      checkoutUrl,
      status: "PENDING",
      createdByUid: caller.uid,
      createdAtUtc: new Date().toISOString(),
    });

    return res.status(200).json({
      ok: true,
      sessionId,
      gateway: provider,
      amount: numericAmount,
      currencyCode: currency,
      checkoutUrl,
      status: "PENDING",
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err.message || err) });
  }
});

/**
 * Phase 4B-2: Verified Webhook for Escrow Deposits & Wallet Top-Ups (Tap / MyFatoorah / Stripe)
 */
app.post("/escrowDepositWebhook", async (req, res) => {
  try {
    const secret = process.env.ESCROW_WEBHOOK_SECRET || "";
    const sigHeader = String(req.headers["x-escrow-signature"] || req.headers["hashstring"] || "");
    const rawBody = req.rawBody ? req.rawBody.toString("utf8") : JSON.stringify(req.body || {});
    const expectedSig = crypto.createHmac("sha256", secret).update(rawBody, "utf8").digest("hex");
    if (!secret || !safeCompare(sigHeader, expectedSig)) {
      return res.status(401).json({ ok: false, error: "Invalid escrow webhook HMAC signature" });
    }
    const body = req.body || {};
    const status = String(body.status || "").toUpperCase();
    if (!["CAPTURED", "PAID", "SUCCEEDED", "SUCCESSFUL"].includes(status)) {
      return res.status(200).json({ ok: true, ignored: status || "PENDING" });
    }
    const sessionId = String(body.sessionId || body.reference || `DEP_${Date.now()}`);
    const businessId = String(body.businessId || "");
    const jobId = String(body.jobId || "");
    const amount = Number(body.amount || 0);
    const currencyCode = String(body.currencyCode || "QAR").toUpperCase();
    const nowIso = new Date().toISOString();
    const depositRef = db.collection("escrow_deposits").doc(sessionId);
    const sessionRef = db.collection("escrow_deposit_sessions").doc(sessionId);
    const outcome = await db.runTransaction(async (tx) => {
      const snap = await tx.get(depositRef);
      if (snap.exists) {
        return { duplicate: true, sessionId };
      }
      tx.set(depositRef, {
        sessionId,
        businessId,
        jobId,
        amount,
        currencyCode,
        gateway: String(body.gateway || "TAP").toUpperCase(),
        status: "SETTLED",
        settledAtUtc: nowIso,
      });
      tx.set(sessionRef, { status: "SETTLED", settledAtUtc: nowIso }, { merge: true });
      if (businessId) {
        tx.set(firestoreDb.collection("businesses").doc(businessId), {
          escrowBalance: admin.firestore.FieldValue.increment(amount),
          lastEscrowDepositAtUtc: nowIso,
        }, { merge: true });
      }
      if (jobId) {
        tx.set(db.collection("partner_jobs").doc(jobId), {
          escrowFunded: true,
          escrowSessionId: sessionId,
          escrowFundedAtUtc: nowIso,
        }, { merge: true });
      }
      return { duplicate: false, settled: true, sessionId, amount, currencyCode };
    });
    return res.status(200).json({ ok: true, ...outcome });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err.message || err) });
  }
});

/**
 * Phase 4A: Background Firestore Snapshot Worker for Real Device FCM Push Alerts
 */
function startPartnerPushListeners() {
  let jobsInitialized = false;
  db.collection("partner_jobs").onSnapshot(async (snapshot) => {
    if (!jobsInitialized) {
      jobsInitialized = true;
      return;
    }
    for (const change of snapshot.docChanges()) {
      const after = change.doc.data() || {};
      const jobId = change.doc.id;
      const title = after.title || "Marketplace Job";
      const amountText = `${after.currencyCode || "QAR"} ${Number(after.rewardAmount || 0).toFixed(2)}`;
      if (change.type === "added" && after.status === "open") {
        const partnersSnap = await db
          .collection("partner_profiles")
          .where("isVerified", "==", true)
          .where("type", "==", String(after.requiredPartnerType || ""))
          .limit(50)
          .get();
        const tokenLists = await Promise.all(partnersSnap.docs.map((doc) => collectRenderPartnerTokens(doc.id)));
        await sendRenderFcmToTokens(
          tokenLists.flat(),
          {
            title: `New Job: ${title}`,
            body: `${after.pickupLocation || "Pickup"} -> ${after.dropoffLocation || "Dropoff"} (${amountText})`,
          },
          { type: "PARTNER_JOB_NEW", jobId, businessId: after.businessId || "" }
        );
      } else if (change.type === "modified") {
        if (after.assignedPartnerId) {
          const pTokens = await collectRenderPartnerTokens(after.assignedPartnerId);
          await sendRenderFcmToTokens(
            pTokens,
            {
              title: `Job ${String(after.status || "").toUpperCase()}: ${title}`,
              body: `Job ${jobId} is now ${after.status} (${amountText}).`,
            },
            { type: "PARTNER_JOB_STATUS", jobId, status: after.status || "" }
          );
        }
        if (after.businessId) {
          const bTokens = await collectRenderBusinessTokens(after.businessId);
          await sendRenderFcmToTokens(
            bTokens,
            {
              title: `Partner Job Update: ${title}`,
              body: `Status changed to ${String(after.status || "").toUpperCase()}.`,
            },
            { type: "BUSINESS_JOB_STATUS", jobId, status: after.status || "" }
          );
        }
      }
    }
  }, (err) => console.error("partner_jobs FCM listener error:", err));
  let chatInitialized = false;
  db.collection("partner_chat_messages").onSnapshot(async (snapshot) => {
    if (!chatInitialized) {
      chatInitialized = true;
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== "added") continue;
      const after = change.doc.data() || {};
      const isFromPartner = String(after.senderRole || "").toUpperCase() === "PARTNER";
      const tokens = isFromPartner
        ? await collectRenderBusinessTokens(after.businessId || "")
        : await collectRenderPartnerTokens(after.partnerId || "");
      await sendRenderFcmToTokens(
        tokens,
        {
          title: `Message from ${after.senderName || "TMG"}`,
          body: after.attachmentUrl ? "[Attachment] " + (after.text || "Shared proof") : (after.text || "New message"),
        },
        { type: "PARTNER_CHAT_MESSAGE", jobId: after.jobId || "", messageId: change.doc.id }
      );
    }
  }, (err) => console.error("partner_chat_messages FCM listener error:", err));
  let withdrawalsInitialized = false;
  db.collection("partner_withdrawals").onSnapshot(async (snapshot) => {
    if (!withdrawalsInitialized) {
      withdrawalsInitialized = true;
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== "modified") continue;
      const after = change.doc.data() || {};
      const status = String(after.status || "").toUpperCase();
      if (!["PROCESSING", "PAID", "FAILED"].includes(status)) continue;
      const tokens = await collectRenderPartnerTokens(after.partnerId || "");
      const amountText = `${after.currencyCode || "QAR"} ${Number(after.amount || 0).toFixed(2)}`;
      await sendRenderFcmToTokens(
        tokens,
        {
          title: `Payout ${status}: ${amountText}`,
          body: status === "PAID"
            ? `Disbursed via ${after.payoutMethod || "Gateway"} (Ref: ${after.referenceCode || change.doc.id}).`
            : `Withdrawal ${change.doc.id} status updated to ${status}.`,
        },
        { type: "PARTNER_PAYOUT_STATUS", requestId: change.doc.id, status }
      );
    }
  }, (err) => console.error("partner_withdrawals FCM listener error:", err));
  let notificationsInitialized = false;
  db.collection("marketplace_partner_notifications").onSnapshot(async (snapshot) => {
    if (!notificationsInitialized) {
      notificationsInitialized = true;
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== "added") continue;
      const after = change.doc.data() || {};
      const role = String(after.recipientRole || "").toUpperCase();
      const recipientId = String(after.recipientId || "").trim();
      if (!recipientId) continue;
      const tokens = role === "PARTNER"
        ? await collectRenderPartnerTokens(recipientId)
        : role === "BUSINESS"
          ? await collectRenderBusinessTokens(recipientId)
          : [];
      if (!tokens || tokens.length === 0) continue;
      await sendRenderFcmToTokens(
        tokens,
        {
          title: String(after.title || "TMG Enterprise Alert"),
          body: String(after.body || after.message || "You have a new update in TMG Enterprise."),
        },
        {
          type: "MARKETPLACE_NOTIFICATION",
          notificationId: change.doc.id,
          recipientRole: role,
          recipientId,
        }
      );
    }
  }, (err) => console.error("marketplace_partner_notifications FCM listener error:", err));
}

const _geoTelemetryCache = new Map();
const GEO_CACHE_TTL_MS = 15 * 60 * 1000;

function _parseUserAgentSummary(uaRaw) {
  const ua = String(uaRaw || "");
  let browser = "Client";
  if (/Edg\//i.test(ua)) browser = "Microsoft Edge";
  else if (/OPR\/|Opera/i.test(ua)) browser = "Opera";
  else if (/Chrome\//i.test(ua) && !/Edg\//i.test(ua)) browser = "Google Chrome";
  else if (/Firefox\//i.test(ua)) browser = "Mozilla Firefox";
  else if (/Safari\//i.test(ua) && !/Chrome\//i.test(ua)) browser = "Apple Safari";
  else if (/Dart\//i.test(ua)) browser = "TMG Native App";

  let os = "";
  if (/Windows NT/i.test(ua)) os = "Windows";
  else if (/Android/i.test(ua)) os = "Android";
  else if (/iPhone|iPad|iPod/i.test(ua)) os = "iOS";
  else if (/Mac OS X/i.test(ua)) os = "macOS";
  else if (/Linux/i.test(ua)) os = "Linux";

  return os ? `${browser} (${os})` : browser;
}

async function verifyTenantSecurityOwner(req, res, authClient = admin.auth(), firestoreDb = db) {
  const authHeader = String(req.headers.authorization || "");
  const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
  if (!idToken) {
    res.status(401).json({ error: "Missing Firebase ID token" });
    return null;
  }
  if (!admin.apps.length && authClient === admin.auth()) {
    res.status(503).json({ error: "Firebase Admin SDK not initialized" });
    return null;
  }
  let decoded;
  try {
    decoded = await authClient.verifyIdToken(idToken, true);
  } catch (_) {
    res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    return null;
  }
  const businessId = String((req.body || {}).businessId || "").trim();
  if (!/^[a-zA-Z0-9_-]{4,128}$/.test(businessId)) {
    res.status(400).json({ error: "A valid businessId is required" });
    return null;
  }
  const uid = String(decoded.uid || "").trim();
  const tenantRef = firestoreDb.collection("businesses").doc(businessId);
  const [tenantSnap, memberSnap] = await Promise.all([
    tenantRef.get(),
    tenantRef.collection("members").doc(uid).get(),
  ]);
  if (!tenantSnap.exists) {
    res.status(404).json({ error: "Workspace not found" });
    return null;
  }
  const tenantData = tenantSnap.data() || {};
  const memberData = memberSnap.exists ? (memberSnap.data() || {}) : {};
  const memberStatus = String(memberData.status || "").trim().toUpperCase();
  const memberRole = String(memberData.role || "").trim().toUpperCase();
  const memberPerms = Array.isArray(memberData.permissions) ? memberData.permissions.map(String) : [];

  const isOwnerOrSecurityAdmin =
    String(tenantData.ownerUid || "") === uid ||
    (memberSnap.exists &&
      (memberStatus === "ACTIVE" || memberStatus === "") &&
      (["OWNER", "BOSS", "PERSONAL"].includes(memberRole) ||
        memberPerms.includes("security.devices.manage") ||
        memberPerms.includes("tenant.update")));

  if (!isOwnerOrSecurityAdmin) {
    res.status(403).json({ error: "An active owner actor session is required" });
    return null;
  }
  return { decoded, uid, businessId, tenantRef };
}

function createRevokeTenantDeviceHandler({ authClient = admin.auth(), firestoreDb = db } = {}) {
  return async (req, res) => {
    try {
      const ctx = await verifyTenantSecurityOwner(req, res, authClient, firestoreDb);
      if (!ctx) return;

      const targetDeviceId = String((req.body || {}).targetDeviceId || "").trim();
      if (!/^[a-zA-Z0-9._:-]{4,160}$/.test(targetDeviceId)) {
        return res.status(400).json({ error: "A valid targetDeviceId is required" });
      }

      const deviceRef = ctx.tenantRef.collection("trusted_devices").doc(targetDeviceId);
      const auditRef = ctx.tenantRef.collection("security_events").doc();
      const nowIso = new Date().toISOString();

      await firestoreDb.runTransaction(async (tx) => {
        const deviceSnap = await tx.get(deviceRef);
        if (!deviceSnap.exists) {
          const missing = new Error("Trusted device not found");
          missing.code = "trusted-device-not-found";
          throw missing;
        }
        const device = deviceSnap.data() || {};
        if (String(device.businessId || ctx.businessId) !== ctx.businessId || device.revoked === true) {
          const conflict = new Error("Trusted device is not active");
          conflict.code = "trusted-device-not-active";
          throw conflict;
        }
        tx.update(deviceRef, {
          revoked: true,
          revokedByUid: ctx.uid,
          revokedAtUtc: nowIso,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.create(auditRef, {
          eventType: "DEVICE_REVOKED",
          businessId: ctx.businessId,
          targetDeviceId,
          actorUid: ctx.uid,
          timestampUtc: admin.firestore.FieldValue.serverTimestamp(),
        });
      });

      return res.status(200).json({ success: true, targetDeviceId });
    } catch (err) {
      if (err && err.code === "trusted-device-not-found") {
        return res.status(404).json({ error: "Trusted device not found" });
      }
      if (err && err.code === "trusted-device-not-active") {
        return res.status(409).json({ error: err.message });
      }
      console.error("POST /revokeTenantDevice failed:", err);
      return res.status(500).json({ error: "Unable to revoke tenant device" });
    }
  };
}

function createRevokeAllTenantDevicesHandler({ authClient = admin.auth(), firestoreDb = db } = {}) {
  return async (req, res) => {
    try {
      const ctx = await verifyTenantSecurityOwner(req, res, authClient, firestoreDb);
      if (!ctx) return;

      const devicesSnap = await ctx.tenantRef.collection("trusted_devices").get();
      const batch = firestoreDb.batch();
      let revokedCount = 0;
      const nowIso = new Date().toISOString();

      devicesSnap.forEach((doc) => {
        if ((doc.data() || {}).revoked !== true) {
          batch.update(doc.ref, {
            revoked: true,
            revokedAt: admin.firestore.FieldValue.serverTimestamp(),
            revokedAtUtc: nowIso,
            revokedByUid: ctx.uid,
            revokedReason: "LOGOUT_ALL_DEVICES",
          });
          revokedCount += 1;
        }
      });

      const auditRef = ctx.tenantRef.collection("security_events").doc();
      batch.set(auditRef, {
        eventType: "ALL_DEVICES_REVOKED",
        businessId: ctx.businessId,
        actorUid: ctx.uid,
        revokedCount,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      await batch.commit();
      await authClient.revokeRefreshTokens(ctx.uid);

      return res.status(200).json({ ok: true, revokedCount });
    } catch (err) {
      console.error("POST /revokeAllTenantDevices failed:", err);
      return res.status(500).json({ error: "Unable to revoke all tenant devices" });
    }
  };
}

app.post("/revokeTenantDevice", createRevokeTenantDeviceHandler());
app.post("/revokeAllTenantDevices", createRevokeAllTenantDevicesHandler());

app.post("/api/device-intel/repair-tickets", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });
    if (!admin.apps.length) return res.status(503).json({ error: "Firebase Admin SDK not initialized" });
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const body = req.body || {};
    const businessId = String(body.businessId || "").trim();
    const ticketId = String(body.ticketId || "").trim();
    if (!businessId || !ticketId) {
      return res.status(400).json({ error: "businessId and ticketId are required" });
    }
    const memberSnap = await db.collection("businesses").doc(businessId).collection("members").doc(decoded.uid).get();
    const tenantSnap = await db.collection("businesses").doc(businessId).get();
    if (!tenantSnap.exists || (!memberSnap.exists && String((tenantSnap.data() || {}).ownerUid || "") !== decoded.uid)) {
      return res.status(403).json({ error: "Active tenant membership required" });
    }
    await db.collection("businesses").doc(businessId).collection("repair_tickets").doc(ticketId).set({
      ...body,
      updatedByUid: decoded.uid,
      updatedAtUtc: new Date().toISOString(),
    }, { merge: true });
    return res.status(200).json({ ok: true, ticketId });
  } catch (err) {
    return res.status(500).json({ error: "Unable to sync repair ticket" });
  }
});

app.post("/api/device-intel/sla-contracts", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });
    if (!admin.apps.length) return res.status(503).json({ error: "Firebase Admin SDK not initialized" });
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const body = req.body || {};
    const businessId = String(body.businessId || "").trim();
    const contractId = String(body.contractId || "").trim();
    if (!businessId || !contractId) {
      return res.status(400).json({ error: "businessId and contractId are required" });
    }
    const memberSnap = await db.collection("businesses").doc(businessId).collection("members").doc(decoded.uid).get();
    const tenantSnap = await db.collection("businesses").doc(businessId).get();
    if (!tenantSnap.exists || (!memberSnap.exists && String((tenantSnap.data() || {}).ownerUid || "") !== decoded.uid)) {
      return res.status(403).json({ error: "Active tenant membership required" });
    }
    await db.collection("businesses").doc(businessId).collection("sla_contracts").doc(contractId).set({
      ...body,
      updatedByUid: decoded.uid,
      updatedAtUtc: new Date().toISOString(),
    }, { merge: true });
    return res.status(200).json({ ok: true, contractId });
  } catch (err) {
    return res.status(500).json({ error: "Unable to sync SLA contract" });
  }
});

app.get("/api/device-telemetry", async (req, res) => {
  try {
    const fwd = String(req.headers["cf-connecting-ip"] || req.headers["x-forwarded-for"] || "").split(",")[0].trim();
    const rawIp = fwd || String(req.socket?.remoteAddress || "").replace(/^::ffff:/, "").trim();
    const clientAgent = _parseUserAgentSummary(req.headers["user-agent"]);
    const isPrivateIp = !rawIp || /^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|::1|localhost)/i.test(rawIp);

    if (isPrivateIp) {
      return res.json({
        ok: true,
        ip: rawIp || "local",
        city: "",
        region: "",
        country: "",
        countryCode: String(req.headers["cf-ipcountry"] || "").trim().toUpperCase(),
        isp: "Local Network",
        clientAgent,
      });
    }

    const cached = _geoTelemetryCache.get(rawIp);
    if (cached && (Date.now() - cached.ts) < GEO_CACHE_TTL_MS) {
      return res.json({ ...cached.data, clientAgent });
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4500);
    try {
      const geoResp = await fetch("https://ipwho.is/" + encodeURIComponent(rawIp), {
        signal: controller.signal,
        headers: { "Accept": "application/json" },
      });
      const geo = await geoResp.json();
      const payload = {
        ok: true,
        ip: rawIp,
        city: geo && geo.success !== false ? String(geo.city || "").trim() : "",
        region: geo && geo.success !== false ? String(geo.region || "").trim() : "",
        country: geo && geo.success !== false ? String(geo.country || "").trim() : "",
        countryCode: geo && geo.success !== false ? String(geo.country_code || "").trim().toUpperCase() : "",
        timezone: geo && geo.success !== false && geo.timezone ? String(geo.timezone.id || "").trim() : "",
        isp: geo && geo.success !== false && geo.connection ? String(geo.connection.isp || geo.connection.org || "").trim() : "",
        clientAgent,
      };
      _geoTelemetryCache.set(rawIp, { ts: Date.now(), data: payload });
      return res.json(payload);
    } finally {
      clearTimeout(timer);
    }
  } catch (err) {
    return res.status(200).json({
      ok: false,
      city: "",
      region: "",
      country: "",
      countryCode: "",
      isp: "",
      clientAgent: _parseUserAgentSummary(req.headers["user-agent"]),
    });
  }
});

function createEstablishActorSessionHandler(authClient = admin.auth(), firestoreDb = db) {
  return async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
      if (!idToken) {
        return res.status(401).json({ error: "Missing Firebase ID token" });
      }
      if (!admin.apps.length && authClient === admin.auth()) {
        return res.status(503).json({ error: "Firebase Admin SDK not initialized" });
      }

      let decoded;
      try {
        decoded = await authClient.verifyIdToken(idToken, true);
      } catch (_) {
        return res.status(401).json({ error: "Invalid or expired Firebase ID token" });
      }

      const uid = String(decoded.uid || "").trim();
      const body = req.body || {};
      const businessId = String(body.businessId || "").trim();
      const deviceId = String(body.deviceId || "").trim();
      const requestedBranchId = String(body.branchId || "").trim();

      if (!uid) {
        return res.status(401).json({ error: "Authenticated user UID is missing" });
      }
      if (!/^[a-zA-Z0-9._-]{3,120}$/.test(businessId)) {
        return res.status(400).json({ error: "Valid businessId is required" });
      }
      if (!/^[a-zA-Z0-9._:-]{4,160}$/.test(deviceId)) {
        return res.status(400).json({ error: "Valid deviceId is required" });
      }

      const tenantRef = firestoreDb.collection("businesses").doc(businessId);
      const memberRef = tenantRef.collection("members").doc(uid);
      const deviceRef = tenantRef.collection("trusted_devices").doc(deviceId);

      const [tenantSnap, memberSnap, deviceSnap] = await Promise.all([
        tenantRef.get(),
        memberRef.get(),
        deviceRef.get(),
      ]);

      // P0-03: Explicit tenant existence and active lifecycle verification
      if (!tenantSnap.exists) {
        return res.status(403).json({ error: "Business tenant does not exist" });
      }
      const tenantData = tenantSnap.data() || {};
      const tenantLifecycle = String(
        tenantData.lifecycleState || tenantData.status || "active"
      ).trim().toLowerCase();
      if (
        tenantData.isBlocked === true ||
        ["suspended", "blocked", "archived", "deleted"].includes(tenantLifecycle)
      ) {
        return res.status(403).json({ error: "Business tenant is suspended or inactive" });
      }

      if (!memberSnap.exists) {
        return res.status(403).json({ error: "No active membership found for this business" });
      }

      const member = memberSnap.data() || {};
      const memberStatus = String(member.status || "").trim().toLowerCase();
      if (memberStatus !== "active") {
        return res.status(403).json({ error: "Workspace membership is inactive or suspended" });
      }
      if (member.userId && String(member.userId).trim() !== uid) {
        return res.status(403).json({ error: "Membership userId mismatch" });
      }

      const role = String(member.role || "WORKER").trim().toUpperCase();
      const permissions = Array.isArray(member.permissions)
        ? member.permissions.map((p) => String(p))
        : [];
      const branchIds = Array.isArray(member.branchIds) && member.branchIds.length > 0
        ? member.branchIds.map((b) => String(b))
        : ["ALL"];

      let branchId = requestedBranchId;
      if (!branchId) {
        branchId = branchIds.includes("ALL") ? "ALL" : branchIds[0];
      }
      if (!branchIds.includes("ALL") && !branchIds.includes(branchId)) {
        return res.status(403).json({ error: "Requested branchId is not authorized for this member" });
      }

      const nowIso = new Date().toISOString();
      if (deviceSnap.exists) {
        const dev = deviceSnap.data() || {};
        if (dev.revoked === true) {
          return res.status(403).json({ error: "This device has been revoked by a security administrator" });
        }
        if (String(dev.userId || "").trim() !== uid || String(dev.businessId || "").trim() !== businessId) {
          return res.status(403).json({ error: "Trusted device is bound to a different user or tenant" });
        }
        if (String(dev.actorRole || "").trim().toUpperCase() !== role) {
          return res.status(403).json({ error: "Trusted device role binding mismatch" });
        }
        // P0-C: Exact trusted-device branch consistency matching firestore.rules
        const devBranch = String(dev.branchId || "").trim();
        if (!devBranch || devBranch !== branchId) {
          return res.status(403).json({ error: "Trusted device branch binding mismatch" });
        }
        await deviceRef.update({ lastSeenAtUtc: nowIso });
      } else {
        // P0-B: Explicit verified owner UID required for first-device bootstrap
        const ownerUid = String(tenantData.ownerUid || tenantData.workspaceOwnerId || "").trim();
        if (role !== "BOSS" || !ownerUid || ownerUid !== uid) {
          return res.status(403).json({
            error: "Untrusted device: explicit verified Business Owner identity is required for initial device bootstrap",
          });
        }

        // P0-A: Atomic first-device bootstrap transaction preventing concurrent enrollment race
        const bootstrapRef = tenantRef.collection("security_bootstrap").doc("first_device");
        let bootstrapPermitted = false;
        if (typeof firestoreDb.runTransaction !== "function") {
          return res.status(503).json({
            error: "Atomic Firestore transactions are required for initial device bootstrap",
          });
        }

        await firestoreDb.runTransaction(async (tx) => {
          const [bootSnap, txDevSnap] = await Promise.all([
            tx.get(bootstrapRef),
            tx.get(deviceRef),
          ]);
          if (bootSnap.exists || txDevSnap.exists) {
            bootstrapPermitted = false;
            return;
          }
          bootstrapPermitted = true;
          tx.set(bootstrapRef, {
            initialDeviceId: deviceId,
            enrolledByUid: uid,
            enrolledAtUtc: nowIso,
          });
          tx.set(deviceRef, {
            userId: uid,
            businessId,
            branchId,
            actorRole: role,
            revoked: false,
            enrolledAtUtc: nowIso,
            lastSeenAtUtc: nowIso,
          });
        });

        if (!bootstrapPermitted) {
          return res.status(403).json({
            error: "Initial device bootstrap already completed; authorize additional devices from an existing trusted device",
          });
        }
      }

      // P0-04: Embed verified membership permissions directly in custom claims
      const claims = {
        actorSession: true,
        businessId,
        branchId,
        role,
        deviceId,
        permissions,
      };
      const customToken = await authClient.createCustomToken(uid, claims);
      const businessName = String(
        member.businessName || tenantData.bossName || tenantData.name || businessId
      ).trim();

      return res.status(200).json({
        ok: true,
        customToken,
        actorSession: {
          uid,
          businessId,
          businessName,
          branchId,
          role,
          permissions,
          deviceId,
        },
      });
    } catch (err) {
      return res.status(500).json({ error: err && err.message ? err.message : "Failed to establish actor session" });
    }
  };
}

app.post("/api/auth/establish-actor-session", createEstablishActorSessionHandler());

const { registerMarketingRenderRoutes } = require("./media/marketing_render_routes");
registerMarketingRenderRoutes({
  app,
  authClient: admin.auth(),
  firestoreDb: db,
});

const { registerMarketplaceOrderRoutes } = require("./marketplace_orders");
registerMarketplaceOrderRoutes({
  app, authClient: admin.auth(), firestoreDb: db,
  FieldValue: admin.firestore.FieldValue,
});

const { registerEnterpriseAccountRoutes } = require("./enterprise_account_routes");
registerEnterpriseAccountRoutes({
  app,
  authClient: admin.auth(),
  firestoreDb: db,
});

const PORT = process.env.PORT || 3000;
if (require.main === module) {
  app.listen(PORT, "0.0.0.0", () => { console.log(`TMG Render Backend listening on 0.0.0.0:${PORT}`); });
}
module.exports = { app, activateVerifiedSubscription, validateCanonicalSubscriptionPayment, verifyStripeWebhookTimestamp, createAiProxyHandler, createAdminAuditHandler, createAdminPaymentVerifyHandler, createLicenseIssueHandler, createEstablishActorSessionHandler, ALLOWED_AI_MODELS };
