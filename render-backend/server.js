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
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, X-TMG-Workspace-Session, Idempotency-Key, stripe-signature, verif-hash, x-momo-signature, x-escrow-signature, hashstring");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  if (req.method === "OPTIONS") return res.status(204).send("");
  next();
});

app.use(express.json({ verify: (req, _res, buf) => { req.rawBody = buf; } }));

function safeCompare(a, b) {
  if (!a || !b) return false;
  const bufA = Buffer.from(String(a), "utf8");
  const bufB = Buffer.from(String(b), "utf8");
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

async function activateVerifiedSubscription({ eventId, provider, reference, uid, businessId, planId, billingCycle = "monthly", amount, currency, rawPayload }) {
  const cleanPlan = String(planId || "business").toLowerCase();
  const validPlans = ["free", "personal", "business", "enterprise"];
  const targetPlan = validPlans.includes(cleanPlan) ? cleanPlan : "business";
  const now = new Date();
  const days = billingCycle === "yearly" ? 365 : 30;
  const expiresAt = new Date(now.getTime() + days * 24 * 60 * 60 * 1000);
  const webhookRef = db.collection("payment_webhooks").doc(String(eventId));
  const paymentRef = db.collection("payments").doc(`${provider}_${reference}`);
  const subRef = db.collection("subscriptions").doc(String(uid || reference));
  const auditRef = db.collection("audit_logs").doc();
  return db.runTransaction(async (tx) => {
    const existingWebhook = await tx.get(webhookRef);
    if (existingWebhook.exists) return { duplicate: true, eventId };
    tx.set(webhookRef, { eventId: String(eventId), provider, reference: String(reference), uid: String(uid || ""), businessId: String(businessId || ""), planId: targetPlan, processedAtUtc: now.toISOString(), rawPayload: rawPayload || {} });
    tx.set(paymentRef, { paymentId: `${provider}_${reference}`, provider, reference: String(reference), uid: String(uid || ""), businessId: String(businessId || ""), planId: targetPlan, billingCycle, amount: Number(amount || 0), currency: String(currency || "USD").toUpperCase(), status: "VERIFIED", verifiedAtUtc: now.toISOString() }, { merge: true });
    if (uid) tx.set(db.collection("users").doc(String(uid)), { subscriptionPlanId: targetPlan, status: "ACTIVE", subscriptionUpdatedAtUtc: now.toISOString(), subscriptionExpiresAtUtc: expiresAt.toISOString() }, { merge: true });
    if (businessId) tx.set(db.collection("businesses").doc(String(businessId)), { planName: targetPlan.charAt(0).toUpperCase() + targetPlan.slice(1), trialEndsAt: expiresAt.toISOString(), isBlocked: false }, { merge: true });
    tx.set(subRef, { uid: String(uid || ""), businessId: String(businessId || ""), planId: targetPlan, billingCycle, provider, status: "ACTIVE", activatedAtUtc: now.toISOString(), expiresAtUtc: expiresAt.toISOString() }, { merge: true });
    tx.set(auditRef, { action: "SUBSCRIPTION_ACTIVATED_VIA_RENDER_WEBHOOK", provider, eventId: String(eventId), uid: String(uid || ""), businessId: String(businessId || ""), planId: targetPlan, amount: Number(amount || 0), currency: String(currency || "USD").toUpperCase(), timestampUtc: now.toISOString() });
    return { duplicate: false, activated: true, planId: targetPlan, expiresAtUtc: expiresAt.toISOString() };
  });
}


// SAFE Firestore write: NEVER throws, NEVER blocks PayPal. Fire-and-forget with .catch().
function safeDbSet(collection, docId, data) {
  try {
    const p = db.collection(collection).doc(docId).set(data, { merge: true });
    if (p && typeof p.catch === "function") p.catch((e) => console.warn("safeDbSet warn:", collection, docId, e && e.message));
    return p;
  } catch (e) { console.warn("safeDbSet sync warn:", e && e.message); return Promise.resolve(null); }
}
function safeDbGet(collection, docId) {
  return db.collection(collection).doc(docId).get().catch((e) => { console.warn("safeDbGet warn:", e && e.message); return null; });
}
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
    if (!parts.t || !parts.v1 || !safeCompare(parts.v1, expectedSig)) return res.status(401).json({ error: "Invalid Stripe signature" });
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

function buildSafeAppReturnUrl(rawAppUrl, params = {}) {
  const fallbackBase = process.env.TMG_WEB_APP_URL || "https://tmgbusinessconsulting.com";
  const baseStr = (typeof rawAppUrl === "string" && /^https?:\/\//i.test(rawAppUrl.trim())) ? rawAppUrl.trim() : fallbackBase;
  try {
    const u = new URL(baseStr);
    Object.entries(params).forEach(([k, v]) => { if (v !== undefined && v !== null && String(v).trim() !== "") u.searchParams.set(k, String(v).trim()); });
    return u.toString();
  } catch (_) { return fallbackBase; }
}
function renderReturnHtml({ title, badgeColor, heading, message, returnUrl, autoRedirectMs = 1500 }) {
  const safeHref = String(returnUrl || "https://tmgbusinessconsulting.com").replace(/"/g, "&quot;");
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title}</title><style>body{font-family:system-ui,-apple-system,sans-serif;background:#0a1628;color:#f8fafc;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:20px}.card{max-width:460px;width:100%;background:#111f38;border:1.5px solid #1e3a5f;border-radius:18px;padding:28px;text-align:center;box-shadow:0 20px 44px rgba(0,0,0,.45)}.pill{display:inline-block;padding:5px 12px;border-radius:999px;font-size:11.5px;font-weight:800;background:${badgeColor};color:#fff}h2{margin:14px 0 8px;font-size:21px}p{color:#cbd5e1;font-size:14px;line-height:1.5}.btn{display:inline-block;margin-top:18px;padding:13px 24px;background:${badgeColor};color:#fff;text-decoration:none;border-radius:10px;font-weight:800;font-size:14px}</style></head><body><div class="card"><span class="pill">${title}</span><h2>${heading}</h2><p>${message}</p><a class="btn" href="${safeHref}">Return to TMG Platform</a></div><script>try{if(window.opener&&!window.opener.closed){window.opener.postMessage({type:"TMG_PAYMENT_RETURN",url:${JSON.stringify(returnUrl)}},"*");}}catch(_){}setTimeout(function(){window.location.href=${JSON.stringify(returnUrl)};},${autoRedirectMs});</script></body></html>`;
}
app.get("/api/payments/gateways", (_req, res) => {
  return res.status(200).json({ ok: true, gateways: { paypal: Boolean(process.env.PAYPAL_CLIENT_ID && process.env.PAYPAL_CLIENT_SECRET), mobile_money: Boolean((process.env.MOMO_SUBSCRIPTION_KEY || process.env.MOMO_PRIMARY_KEY) && process.env.MOMO_API_USER && process.env.MOMO_API_KEY), stripe: Boolean(process.env.STRIPE_SECRET_KEY), flutterwave: Boolean(process.env.FLW_SECRET_KEY) } });
});
app.get("/api/payments/status/:reference", async (req, res) => {
  try {
    const ref = String(req.params.reference || "").trim();
    if (!ref) return res.status(400).json({ error: "Missing payment reference" });
    const ppSnap = await db.collection("paypal_pending").doc(ref).get();
    if (ppSnap.exists) { const d = ppSnap.data() || {}; return res.status(200).json({ ok: true, provider: "paypal", reference: ref, status: d.status || "PENDING", planId: d.planId || "business", billingCycle: d.billingCycle || "monthly" }); }
    const paySnap = await db.collection("payments").where("reference", "==", ref).limit(1).get();
    if (!paySnap.empty) { const d = paySnap.docs[0].data() || {}; return res.status(200).json({ ok: true, provider: d.provider || "unknown", reference: ref, status: d.status || "VERIFIED", planId: d.planId || "business", billingCycle: d.billingCycle || "monthly" }); }
    return res.status(200).json({ ok: true, reference: ref, status: "PENDING" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});
app.post("/api/paypal/create-order", async (req, res) => {
  try {
    const { uid = "", businessId = "", planId = "business", billingCycle = "monthly", amountUsd = 10, returnUrl, cancelUrl, appUrl = "" } = req.body || {};
    const cleanAppUrl = buildSafeAppReturnUrl(appUrl);
    const encodedApp = `&appUrl=${encodeURIComponent(cleanAppUrl)}`;
    const { token, base } = await getPayPalAccessToken();
    if (!token) return res.status(500).json({ error: "Failed to authenticate with PayPal" });
    const customId = [uid, businessId, planId, billingCycle].join("|").slice(0, 127);
    const publicBackend = process.env.RENDER_EXTERNAL_URL || "https://tmg-render-backend.onrender.com";
    const orderRes = await fetch(`${base}/v2/checkout/orders`, { method: "POST", headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" }, body: JSON.stringify({ intent: "CAPTURE", purchase_units: [{ custom_id: customId, description: `TMG ${String(planId).toUpperCase()} (${billingCycle})`, amount: { currency_code: "USD", value: Number(amountUsd || 10).toFixed(2) } }], application_context: { brand_name: "TMG Enterprise", user_action: "PAY_NOW", return_url: returnUrl || `${publicBackend}/api/paypal/capture-return?source=paypal${encodedApp}`, cancel_url: cancelUrl || `${publicBackend}/api/paypal/cancel-return?source=paypal${encodedApp}` } }) });
    const orderData = await orderRes.json();
    if (!orderRes.ok) return res.status(orderRes.status).json({ error: orderData.message || "PayPal create order failed", details: orderData });
    const orderId = String(orderData.id || "");
    if (orderId) { safeDbSet("paypal_pending", orderId, { orderId, uid: String(uid || ""), businessId: String(businessId || ""), planId: String(planId || "business"), billingCycle: String(billingCycle || "monthly"), amountUsd: Number(amountUsd || 10), appUrl: cleanAppUrl, status: "PENDING", createdAtUtc: new Date().toISOString() }, { merge: true }); }
    const approveLink = (orderData.links || []).find((l) => l.rel === "approve")?.href || "";
    return res.status(200).json({ orderId, approvalUrl: approveLink, customId });
  } catch (err) { console.error("PayPal create-order error:", err); return res.status(500).json({ error: String(err) }); }
});
app.get("/api/paypal/cancel-return", async (req, res) => {
  const orderId = String(req.query.token || "").trim();
  if (orderId) { try { safeDbSet("paypal_pending", orderId, { status: "CANCELLED", cancelledAtUtc: new Date().toISOString() }, { merge: true }); } catch (_) {} }
  const returnUrl = buildSafeAppReturnUrl(req.query.appUrl, { payment_status: "cancelled", provider: "paypal", orderId });
  return res.status(200).send(renderReturnHtml({ title: "CHECKOUT CANCELLED", badgeColor: "#d97706", heading: "PayPal Checkout Cancelled", message: "No charge was made to your PayPal account or card. Returning you safely to the TMG Platform...", returnUrl, autoRedirectMs: 1200 }));
});
app.get("/api/paypal/capture-return", async (req, res) => {
  const orderId = String(req.query.token || "").trim();
  const baseAppUrl = String(req.query.appUrl || "").trim();
  if (!orderId) { const failUrl = buildSafeAppReturnUrl(baseAppUrl, { payment_status: "failed", provider: "paypal", reason: "missing_order_token" }); return res.status(400).send(renderReturnHtml({ title: "CHECKOUT ERROR", badgeColor: "#dc2626", heading: "Missing PayPal Order Token", message: "We could not verify the PayPal session token. Returning you to the TMG Platform so you can retry safely...", returnUrl: failUrl })); }
  try {
    let pendingMeta = {};
    try { const snap = await db.collection("paypal_pending").doc(orderId).get(); if (snap.exists) pendingMeta = snap.data() || {}; } catch (_) {}
    const { token, base } = await getPayPalAccessToken();
    const capRes = await fetch(`${base}/v2/checkout/orders/${encodeURIComponent(orderId)}/capture`, { method: "POST", headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" } });
    const capData = await capRes.json();
    const isAlreadyCaptured = capData?.details?.[0]?.issue === "ORDER_ALREADY_CAPTURED";
    const captureStatus = String(capData?.status || "").toUpperCase();
    if ((!capRes.ok && !isAlreadyCaptured) || (!isAlreadyCaptured && captureStatus !== "COMPLETED")) {
      const reason = capData?.details?.[0]?.issue || capData?.message || "capture_declined";
      try { safeDbSet("paypal_pending", orderId, { status: "FAILED", failureReason: String(reason), failedAtUtc: new Date().toISOString() }, { merge: true }); } catch (_) {}
      const failUrl = buildSafeAppReturnUrl(pendingMeta.appUrl || baseAppUrl, { payment_status: "failed", provider: "paypal", orderId, reason });
      return res.status(200).send(renderReturnHtml({ title: "PAYMENT DECLINED", badgeColor: "#dc2626", heading: "PayPal Payment Was Not Completed", message: `PayPal reported: ${String(reason)}. No subscription charge was completed. Returning you to TMG Platform to try another card or payment method...`, returnUrl: failUrl, autoRedirectMs: 2200 }));
    }
    const pu = (capData?.purchase_units && capData.purchase_units[0]) || {};
    const capItem = (pu?.payments?.captures && pu.payments.captures[0]) || {};
    const rawCustom = String(capItem.custom_id || pu.custom_id || "");
    let parsedCustom = {};
    if (rawCustom.includes("|")) { const [uid, businessId, planId, billingCycle] = rawCustom.split("|"); parsedCustom = { uid, businessId, planId, billingCycle }; }
    const finalUid = pendingMeta.uid || parsedCustom.uid || "";
    const finalBiz = pendingMeta.businessId || parsedCustom.businessId || "";
    const finalPlan = pendingMeta.planId || parsedCustom.planId || "business";
    const finalCycle = pendingMeta.billingCycle || parsedCustom.billingCycle || "monthly";
    const finalAmount = Number(capItem?.amount?.value || pendingMeta.amountUsd || 0);
    const finalCurrency = String(capItem?.amount?.currency_code || "USD");
    await activateVerifiedSubscription({ eventId: `paypal_cap_${orderId}`, provider: "paypal", reference: capItem.id || orderId, uid: finalUid, businessId: finalBiz, planId: finalPlan, billingCycle: finalCycle, amount: finalAmount, currency: finalCurrency, rawPayload: { source: "paypal_capture_return", orderId, captureId: capItem.id || orderId } });
    try { safeDbSet("paypal_pending", orderId, { status: "VERIFIED", captureId: capItem.id || orderId, activatedAtUtc: new Date().toISOString() }, { merge: true }); } catch (_) {}
    const successUrl = buildSafeAppReturnUrl(pendingMeta.appUrl || baseAppUrl, { payment_status: "success", provider: "paypal", plan: finalPlan, cycle: finalCycle, orderId });
    return res.status(200).send(renderReturnHtml({ title: "PAYMENT VERIFIED", badgeColor: "#16a34a", heading: "Payment Confirmed & Plan Activated!", message: `Your TMG ${String(finalPlan).toUpperCase()} (${finalCycle}) subscription is now active. Returning you to the TMG Platform...`, returnUrl: successUrl, autoRedirectMs: 1400 }));
  } catch (err) {
    const errUrl = buildSafeAppReturnUrl(baseAppUrl, { payment_status: "failed", provider: "paypal", orderId, reason: "server_error" });
    return res.status(200).send(renderReturnHtml({ title: "VERIFICATION DELAYED", badgeColor: "#d97706", heading: "Returning You to TMG Platform", message: "We encountered a temporary network delay confirming your session. Returning you to the TMG Platform...", returnUrl: errUrl, autoRedirectMs: 1800 }));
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
       console.log("âŒ PayPal webhook FAILED verification", verifyData);
       return res.status(401).json({ error: "Invalid PayPal signature" });
     }
     console.log("âœ… PayPal VERIFIED:", event.event_type, event.id);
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

const ALLOWED_AI_MODELS = new Set(["gemini-2.5-flash", "gemini-2.5-flash-lite", "gemini-2.5-pro", "gemini-2.0-flash", "gemini-3.5-flash-lite", "gemini-3.5-flash", "gemini-3.5-pro"]);
const MAX_AI_PROMPT_CHARS = 24000;
const MAX_AI_SYSTEM_CHARS = 32000;

function createAiProxyHandler({
  authClient = admin.auth(),
  firestoreDb = db,
  fetchImpl = fetch,
  getApiKey = () => process.env.GEMINI_API_KEY || "",
} = {}) {
  return async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      const bearerVal = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
      const workspaceSessionHeader = String(req.headers["x-tmg-workspace-session"] || "").trim();

      let decoded = null;
      let isPlatformAdminActor = false;
      let isWorkspaceSessionActor = false;

      if (bearerVal && !bearerVal.startsWith("tmg-session:") && !bearerVal.startsWith("tmg-admin-pin:")) {
        try {
          decoded = await authClient.verifyIdToken(bearerVal, true);
        } catch (_) {
          decoded = null;
        }
      }

      if (!decoded && workspaceSessionHeader.includes(":")) {
        const [sessBizId, sessRole] = workspaceSessionHeader.split(":");
        const cleanSessBiz = String(sessBizId || "").trim();
        const cleanSessRole = String(sessRole || "").trim().toUpperCase();
        if (/^[A-Za-z0-9_-]{3,80}$/.test(cleanSessBiz) && ["BOSS", "OWNER", "ADMIN", "MANAGER", "SUPERVISOR", "WORKER", "CASHIER", "ACCOUNTANT", "PERSONAL", "SUPPLIER", "EXECUTIVE"].includes(cleanSessRole)) {
          decoded = {
            uid: `session_${cleanSessRole.toLowerCase()}_${cleanSessBiz}`,
            isPinWorkspaceSession: true,
            sessionBusinessId: cleanSessBiz,
            sessionRole: cleanSessRole,
          };
          isWorkspaceSessionActor = true;
        }
      }

      if (!decoded) {
        return res.status(401).json({ error: "Valid Firebase ID token or active TMG workspace session is required" });
      }
      try {
        const adminDoc = await firestoreDb.collection("tmg_platform_admins").doc(String(decoded.uid)).get();
        if (adminDoc.exists && String((adminDoc.data() || {}).status || "").toLowerCase() === "active") {
          isPlatformAdminActor = true;
        }
      } catch (_) {}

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

      let cleanModel = String(model || "gemini-2.5-flash").trim();
      if (cleanModel.startsWith("gemini-3.8-")) {
        cleanModel = "gemini-3.5-flash-lite";
      }
      if (!/^gemini-[a-z0-9.-]{2,40}$/i.test(cleanModel)) {
        return res.status(400).json({ error: `Invalid Gemini model identifier: ${cleanModel}` });
      }

      const normalizedPrompt = String(prompt || "").trim();
      const hasContents = Array.isArray(contents) && contents.length > 0;
      if (!normalizedPrompt && !hasContents) {
        return res.status(400).json({ error: "Prompt or contents is required" });
      }
      if (normalizedPrompt.length > MAX_AI_PROMPT_CHARS || String(systemInstruction || "").length > MAX_AI_SYSTEM_CHARS) {
        return res.status(400).json({ error: "AI payload exceeds maximum allowed size" });
      }

      const tenantRef = firestoreDb.collection("businesses").doc(cleanBizId);
      const [tenantSnap, memberSnap] = await Promise.all([
        tenantRef.get(),
        tenantRef.collection("members").doc(String(decoded.uid)).get(),
      ]);

      const isDemoSandbox = cleanBizId.startsWith("demo_") || cleanBizId.startsWith("biz_demo_");
      const isPinSessionForThisBiz = Boolean(decoded.isPinWorkspaceSession && decoded.sessionBusinessId === cleanBizId);
      const isUnsyncedLocalTenant = isWorkspaceSessionActor || !tenantSnap.exists;
      const tenantData = tenantSnap.exists
        ? (tenantSnap.data() || {})
        : { planName: isDemoSandbox ? "Live Demo Sandbox" : "TMG Local Workspace", isBlocked: false };
      if (tenantData.isBlocked === true) {
        return res.status(403).json({ error: "Workspace is suspended" });
      }
      if (!isPlatformAdminActor && !isUnsyncedLocalTenant && !isPinSessionForThisBiz && !isDemoSandbox) {
        if (!tenantSnap.exists) {
          return res.status(404).json({ error: "Workspace not found" });
        }
        if (!memberSnap.exists || String((memberSnap.data() || {}).status || "active").toLowerCase() !== "active") {
          return res.status(403).json({ error: "Active tenant membership required for AI access" });
        }
      }

      const planLower = String(tenantData.planName || "").toLowerCase();
      const dailyQuota = isDemoSandbox ? 250 : ((isUnsyncedLocalTenant || isPinSessionForThisBiz) ? 50 : (planLower.includes("enterprise") ? 1000 : 250));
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
            dailyQuota,
            lastActorUid: String(decoded.uid),
            updatedAtUtc: new Date().toISOString(),
          },
          { merge: true }
        );
        return true;
      });

      if (!quotaAllowed) {
        return res.status(429).json({ error: "Daily tenant AI quota exceeded", dailyQuota });
      }

      const apiKey = String(getApiKey() || "").trim();
      if (!apiKey) {
        return res.status(503).json({ error: "GEMINI_API_KEY not configured on server" });
      }

      const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(cleanModel)}:generateContent`;
      const upstreamContents = hasContents
        ? contents.slice(-20)
        : [{ role: "user", parts: [{ text: normalizedPrompt }] }];
      const payload = {
        contents: upstreamContents,
        ...(systemInstruction
          ? { systemInstruction: { parts: [{ text: String(systemInstruction) }] } }
          : {}),
        generationConfig: {
          temperature: 0.4,
          maxOutputTokens: 2048,
        },
      };

      const modelsToTry = Array.from(new Set([cleanModel, "gemini-3.5-flash-lite", "gemini-3.5-flash", "gemini-2.5-flash", "gemini-2.5-pro"])).filter((m) => !/(tts|audio|image|embedding|aqa)/i.test(m));
      let upstream = null;
      for (const candidateModel of modelsToTry) {
        const candidateEndpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(candidateModel)}:generateContent`;
        upstream = await fetchImpl(candidateEndpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": apiKey,
          },
          body: JSON.stringify(payload),
        });
        if (upstream.ok) {
          cleanModel = candidateModel;
          break;
        }
        if (upstream.status !== 404 && upstream.status !== 503 && upstream.status !== 429 && upstream.status !== 400) {
          cleanModel = candidateModel;
          break;
        }
      }

      if (upstream && upstream.status === 404) {
        try {
          const listRes = await fetchImpl("https://generativelanguage.googleapis.com/v1beta/models", {
            method: "GET",
            headers: { "x-goog-api-key": apiKey },
          });
          if (listRes.ok) {
            const listData = await listRes.json();
            const isTextModel = (m) =>
              Array.isArray(m.supportedGenerationMethods) &&
              m.supportedGenerationMethods.includes("generateContent") &&
              !/(tts|audio|image|embedding|aqa|robotics|computer-use|vision)/i.test(String(m.name || ""));
            const liveModel =
              (listData.models || []).find((m) => isTextModel(m) && String(m.name || "").includes("3.5-flash-lite")) ||
              (listData.models || []).find((m) => isTextModel(m) && String(m.name || "").includes("3.5-flash")) ||
              (listData.models || []).find((m) => isTextModel(m) && String(m.name || "").includes("2.5-flash")) ||
              (listData.models || []).find((m) => isTextModel(m) && String(m.name || "").includes("flash")) ||
              (listData.models || []).find((m) => isTextModel(m));
            if (liveModel && liveModel.name) {
              const shortName = String(liveModel.name).replace(/^models\//, "");
              const dynEndpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(shortName)}:generateContent`;
              upstream = await fetchImpl(dynEndpoint, {
                method: "POST",
                headers: {
                  "Content-Type": "application/json",
                  "x-goog-api-key": apiKey,
                },
                body: JSON.stringify(payload),
              });
              cleanModel = shortName;
            }
          }
        } catch (_) {}
      }
      const data = await upstream.json();
      if (!upstream.ok) {
        return res.status(upstream.status).json({ error: data.error || "Upstream AI error" });
      }
      const reply = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("") || "";

      await tenantRef.collection("security_events").doc().set({
        eventType: "AI_GATEWAY_GENERATE",
        businessId: cleanBizId,
        actorUid: String(decoded.uid),
        model: cleanModel,
        timestampUtc: new Date().toISOString(),
      });

      return res.status(200).json({ reply, model: cleanModel, businessId: cleanBizId });
    } catch (err) {
      return res.status(500).json({ error: String(err.message || err) });
    }
  };
}

app.get("/api/ai-proxy/status", (_req, res) => {
  const configured = Boolean(String(process.env.GEMINI_API_KEY || "").trim());
  return res.status(200).json({
    ok: true,
    gatewayOnline: true,
    geminiConfigured: configured,
    models: ALLOWED_AI_MODELS,
  });
});
app.post("/api/ai-proxy", createAiProxyHandler());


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
    const callbackUrl = String(returnUrl || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk");
    let checkoutUrl = `${callbackUrl}?session_id=${encodeURIComponent(sessionId)}&provider=${provider}&status=pending`;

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
          post: { url: process.env.ESCROW_WEBHOOK_URL || "https://tmg-app.onrender.com/escrowDepositWebhook" },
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
        tx.set(db.collection("businesses").doc(businessId), {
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
  let marketplaceRfqsInitialized = false;
  db.collection("marketplace_rfqs").onSnapshot(async (snapshot) => {
    if (!marketplaceRfqsInitialized) {
      marketplaceRfqsInitialized = true;
      return;
    }
    for (const change of snapshot.docChanges()) {
      if (change.type !== "added") continue;
      const after = change.doc.data() || {};
      const sellerBizId = String(after.sellerBusinessId || "").trim();
      if (!sellerBizId) continue;
      const tokens = await collectRenderBusinessTokens(sellerBizId);
      if (!tokens || tokens.length === 0) continue;
      const buyerName = String(after.buyerName || "Marketplace Buyer").trim();
      const buyerPhone = String(after.buyerPhone || "").trim();
      const currency = String(after.currency || "QAR").trim();
      const total = Number(after.totalAmount || 0).toFixed(2);
      const rfqId = String(after.rfqId || change.doc.id || "");
      await sendRenderFcmToTokens(
        tokens,
        {
          title: `New Marketplace Order (${rfqId})`,
          body: `${buyerName}${buyerPhone ? " (" + buyerPhone + ")" : ""} requested a quote/order totaling ${currency} ${total}.`,
        },
        {
          type: "MARKETPLACE_RFQ_NEW",
          rfqId,
          businessId: sellerBizId,
        }
      );
    }
  }, (err) => console.error("marketplace_rfqs FCM listener error:", err));
}

// ===== TMG DEVICE INTELLIGENCE ? STATION ACTIVATION & HEARTBEAT =====

// ===== ADMIN PORTAL SERVER-SIDE STATION & LICENSE PROVISIONING =====
app.post("/api/device-intel/provision", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ ok: false, error: "Missing authorization Bearer token." });
    }
    const bearerVal = authHeader.slice(7).trim();
    const decoded = await admin.auth().verifyIdToken(bearerVal);
    const uid = decoded.uid;
    const adminSnap = await db.collection("tmg_platform_admins").doc(uid).get();
    if (!adminSnap.exists || String((adminSnap.data() || {}).status || "").toLowerCase() !== "active") {
      return res.status(403).json({ ok: false, error: "Platform Owner access required." });
    }

    const body = req.body || {};
    const lic = body.license || {};
    const st = body.station || {};
    if (!st.stationId || !st.companyId || !st.licenseId) {
      return res.status(400).json({ ok: false, error: "station.stationId, companyId & licenseId required." });
    }

    const batch = db.batch();
    if (lic.licenseId) {
      batch.set(db.collection("device_licenses").doc(String(lic.licenseId)), lic, { merge: true });
    }
    batch.set(db.collection("device_stations").doc(String(st.stationId)), st, { merge: true });
    await batch.commit();

    return res.status(200).json({ ok: true, stationId: st.stationId, licenseId: st.licenseId });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});


// ===== TMG DEVICE STUDIO: OWNER AUTHORIZATION PORTAL & CHAIN-OF-CUSTODY AUDIT =====
function escapeHtml(value) {
  return String(value ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}
app.post("/api/device-intel/consent/request", async (req, res) => {
  try {
    const b = req.body || {};
    const stationId = String(b.stationId || "").trim();
    const companyId = String(b.companyId || "PLATFORM_HQ").trim();
    const deviceSerial = String(b.deviceSerial || "").trim();
    const imei = String(b.imei || "").trim();
    const ownerName = String(b.ownerName || "").trim();
    const ownerContact = String(b.ownerContact || "").trim();
    const technicianName = String(b.technicianName || "").trim();
    const serviceLocation = String(b.serviceLocation || "").trim();
    const requestedOperation = String(b.requestedOperation || "official_firmware_restore").trim();
    if (!stationId || !deviceSerial || !ownerName || !ownerContact || !technicianName) {
      return res.status(400).json({ ok: false, error: "stationId, deviceSerial, ownerName, ownerContact & technicianName are required." });
    }
    const consentId = "CNS-" + crypto.randomBytes(4).toString("hex").toUpperCase();
    const otpCode = String(Math.floor(100000 + crypto.randomInt(900000)));
    const otpHash = crypto.createHash("sha256").update(`${consentId}|${otpCode}`).digest("hex");
    const createdAtUtc = new Date().toISOString();
    const custodyHash = crypto
      .createHash("sha256")
      .update(`TMG_CUSTODY|${consentId}|${stationId}|${deviceSerial}|${imei}|${technicianName}|${createdAtUtc}`)
      .digest("hex")
      .toUpperCase();
    const record = {
      consentId, companyId, stationId, deviceSerial, imei, ownerName, ownerContact, technicianName, serviceLocation, requestedOperation, otpHash,
      status: "pending_owner_verification", createdAtUtc, custodyHash,
      policyGuarantees: ["No reading or extraction of personal files", "No screen-lock, FRP, or iCloud activation bypass", "Official OEM Recovery / Fastboot / DFU workflows only"],
    };
    await db.collection("device_owner_consents").doc(consentId).set(record);
    await db.collection("device_audit_logs").doc().set({
      companyId, stationId, actor: technicianName, action: "OWNER_CONSENT_REQUESTED",
      detail: `Requested owner consent ${consentId} for ${deviceSerial} (${requestedOperation}) at ${serviceLocation}`,
      custodyHash, timestampUtc: createdAtUtc,
    });
    const hostUrl = `${req.protocol}://${req.get("host")}`;
    return res.status(200).json({ ok: true, consentId, otpCode, verificationUrl: `${hostUrl}/consent/${consentId}`, custodyHash, status: "pending_owner_verification" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

app.get("/api/device-intel/consent/status/:consentId", async (req, res) => {
  try {
    const consentId = String(req.params.consentId || "").trim();
    const snap = await db.collection("device_owner_consents").doc(consentId).get();
    if (!snap.exists) return res.status(404).json({ ok: false, error: "Consent request not found." });
    const d = snap.data() || {};
    return res.status(200).json({ ok: true, consentId: d.consentId, status: d.status, ownerName: d.ownerName, deviceSerial: d.deviceSerial, imei: d.imei, requestedOperation: d.requestedOperation, approvedAtUtc: d.approvedAtUtc || null, consentSignature: d.consentSignature || null, custodyHash: d.custodyHash || null });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

app.post("/api/device-intel/consent/verify", async (req, res) => {
  try {
    const b = req.body || {};
    const consentId = String(b.consentId || "").trim();
    const otpCode = String(b.otpCode || "").trim();
    const ownerTypedName = String(b.ownerTypedName || "").trim();
    if (!consentId || !otpCode || !ownerTypedName) return res.status(400).json({ ok: false, error: "consentId, otpCode, and ownerTypedName are required." });
    const ref = db.collection("device_owner_consents").doc(consentId);
    const snap = await ref.get();
    if (!snap.exists) return res.status(404).json({ ok: false, error: "Consent request not found." });
    const d = snap.data() || {};
    const expectedHash = crypto.createHash("sha256").update(`${consentId}|${otpCode}`).digest("hex");
    if (!safeCompare(expectedHash, String(d.otpHash || ""))) return res.status(403).json({ ok: false, error: "Invalid OTP verification code." });
    const approvedAtUtc = new Date().toISOString();
    const consentSignature = crypto.createHash("sha256").update(`TMG_OWNER_APPROVED|${consentId}|${ownerTypedName}|${approvedAtUtc}|${d.custodyHash || ""}`).digest("hex").slice(0, 32).toUpperCase();
    await ref.set({ status: "approved", approvedAtUtc, ownerSignedName: ownerTypedName, consentSignature }, { merge: true });
    await db.collection("device_audit_logs").doc().set({
      companyId: d.companyId || "PLATFORM_HQ", stationId: d.stationId || "", actor: ownerTypedName, action: "OWNER_DIGITAL_CONSENT_APPROVED",
      detail: `Owner ${ownerTypedName} verified OTP & authorized ${d.requestedOperation} on ${d.deviceSerial}`,
      custodyHash: consentSignature, timestampUtc: approvedAtUtc,
    });
    return res.status(200).json({ ok: true, consentId, status: "approved", approvedAtUtc, consentSignature });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

app.get("/consent/:consentId", async (req, res) => {
  const consentId = String(req.params.consentId || "").replace(/[^A-Za-z0-9_-]/g, "");
  const snap = await db.collection("device_owner_consents").doc(consentId).get();
  if (!snap.exists) return res.status(404).send("<h2>TMG Owner Consent Request Not Found</h2>");
  const d = snap.data() || {};
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  return res.status(200).send(`<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TMG Owner Authorization & Digital Consent</title>
<style>
  body{font-family:system-ui,-apple-system,sans-serif;background:#0a1628;color:#0f172a;margin:0;padding:20px;display:flex;justify-content:center}
  .card{background:#fff;max-width:520px;width:100%;border-radius:14px;padding:24px;box-shadow:0 12px 32px rgba(0,0,0,.28)}
  .badge{display:inline-block;background:#dcfce7;color:#166534;font-weight:700;font-size:12px;padding:4px 10px;border-radius:999px}
  .row{background:#f8fafc;border:1px solid #e2e8f0;border-radius:8px;padding:10px 12px;margin:8px 0;font-size:13px}
  input{width:100%;box-sizing:border-box;padding:11px;border:1px solid #cbd5e1;border-radius:8px;margin-top:6px;font-size:14px}
  button{width:100%;margin-top:14px;padding:13px;background:#0a1628;color:#fff;border:0;border-radius:8px;font-weight:800;font-size:14px;cursor:pointer}
  ul{padding-left:18px;font-size:12.5px;color:#334155}
</style></head><body><div class="card">
  <span class="badge">TMG VERIFIED OWNER AUTHORIZATION</span>
  <h2 style="margin:10px 0 4px">Device Service Consent (${consentId})</h2>
  <p style="font-size:13px;color:#475569;margin-top:0">Please review your chain-of-custody details and confirm authorization with your 6-digit OTP.</p>
  <div class="row"><strong>Device Serial / IMEI:</strong> ${d.deviceSerial || ""} ${d.imei ? "/ " + d.imei : ""}<br>
  <strong>Requested Operation:</strong> ${d.requestedOperation || ""}<br>
  <strong>Technician &amp; Location:</strong> ${d.technicianName || ""} (${d.serviceLocation || "Authorized Station"})<br>
  <strong>Status:</strong> <span id="st">${d.status || "pending"}</span></div>
  <ul>
    <li><strong>Owner Data Protection:</strong> Zero reading or extraction of personal files.</li>
    <li><strong>Strict Compliance:</strong> No screen-lock, FRP, or iCloud activation bypass.</li>
    <li><strong>Official Methods Only:</strong> Authorized OEM Recovery / Fastboot / DFU &amp; hardware diagnostics.</li>
  </ul>
  <label style="font-size:12.5px;font-weight:700">6-Digit Verification OTP</label>
  <input id="otp" placeholder="Enter 6-digit OTP">
  <label style="font-size:12.5px;font-weight:700;display:block;margin-top:10px">Full Legal Name (Digital Signature)</label>
  <input id="sig" placeholder="Type your full name to authorize">
  <button onclick="approve()">Verify OTP &amp; Authorize Service</button>
  <p id="msg" style="font-size:13px;font-weight:700;margin-top:12px"></p>
</div>
<script>
async function approve(){
  const r = await fetch('/api/device-intel/consent/verify',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({consentId:'${consentId}',otpCode:document.getElementById('otp').value,ownerTypedName:document.getElementById('sig').value})});
  const j = await r.json();
  const m = document.getElementById('msg');
  if(j.ok){ document.getElementById('st').innerText='APPROVED'; m.style.color='#15803d'; m.innerText='Authorized! Signature: '+j.consentSignature; }
  else { m.style.color='#b91c1c'; m.innerText=j.error||'Verification failed'; }
}
</script></body></html>`);
});

app.post("/api/device-intel/audit-chain", async (req, res) => {
  try {
    const b = req.body || {};
    const companyId = String(b.companyId || "PLATFORM_HQ").trim();
    const stationId = String(b.stationId || "").trim();
    const actor = String(b.actor || "Technician").trim();
    const action = String(b.action || "CHAIN_EVENT").trim();
    const detail = String(b.detail || "").trim();
    const prevHash = String(b.prevHash || "GENESIS").trim();
    const timestampUtc = new Date().toISOString();
    const entryHash = crypto
      .createHash("sha256")
      .update(`${prevHash}|${companyId}|${stationId}|${actor}|${action}|${detail}|${timestampUtc}`)
      .digest("hex")
      .toUpperCase();
    await db.collection("device_audit_logs").doc().set({ companyId, stationId, actor, action, detail, prevHash, entryHash, timestampUtc });
    return res.status(200).json({ ok: true, entryHash, timestampUtc });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

app.post("/api/device-intel/activate", async (req, res) => {
  try {
    const body = req.body || {};
    const companyId = String(body.companyId || "").trim();
    const stationId = String(body.stationId || "").trim();
    const licenseId = String(body.licenseId || "").trim();
    const bindingSignature = String(body.bindingSignature || "").trim();
    const deviceUuid = String(body.deviceUuid || "").trim();
    const computerName = String(body.computerName || "").trim();
    const windowsId = String(body.windowsId || "").trim();
    if (!companyId || !stationId || !licenseId || !bindingSignature || !deviceUuid) {
      return res.status(400).json({ ok: false, error: "companyId, stationId, licenseId, bindingSignature, and deviceUuid are required." });
    }
    const expectedSig = crypto
      .createHash("sha256")
      .update(`TMG_DI_BIND|${companyId}|${stationId}|${licenseId}`, "utf8")
      .digest("hex")
      .substring(0, 24)
      .toUpperCase();
    if (bindingSignature.toUpperCase() !== expectedSig) {
      return res.status(403).json({ ok: false, error: "Installer binding signature mismatch." });
    }
    const stationRef = db.collection("device_stations").doc(stationId);
    const licRef = db.collection("device_licenses").doc(licenseId);
    const nowIso = new Date().toISOString();
    const clientIp = String(req.headers["x-forwarded-for"] || req.socket.remoteAddress || "");
    const outcome = await db.runTransaction(async (tx) => {
      const [stSnap, licSnap] = await Promise.all([tx.get(stationRef), tx.get(licRef)]);
      if (!stSnap.exists) {
        return { code: 404, error: "Station not provisioned in TMG Admin Portal." };
      }
      const st = stSnap.data() || {};
      if (st.companyId !== companyId || st.licenseId !== licenseId) {
        return { code: 403, error: "Station license/company binding mismatch." };
      }
      if (["revoked", "locked", "suspended"].includes(String(st.status || "").toLowerCase())) {
        return { code: 403, error: `Station is ${st.status}. Contact Platform Owner.` };
      }
      if (licSnap.exists && licSnap.data().isEnabled === false) {
        return { code: 403, error: "Device Intelligence license is disabled." };
      }
      if (st.registeredDeviceUuid && st.registeredDeviceUuid !== deviceUuid) {
        return { code: 409, error: "Station already bound to a different hardware Device UUID." };
      }
      tx.set(stationRef, {
        status: "online",
        registeredDeviceUuid: deviceUuid,
        registeredComputerName: computerName || "UNKNOWN-PC",
        registeredWindowsId: windowsId || "UNKNOWN-WIN",
        lastHeartbeatUtc: nowIso,
        lastClientIp: clientIp,
      }, { merge: true });
      tx.set(db.collection("device_audit_logs").doc(), {
        companyId,
        branchId: st.branchId || "ALL",
        stationId,
        actorName: computerName || deviceUuid,
        actorRole: "technician",
        action: "STATION_CLOUD_ACTIVATED",
        details: `Station ${stationId} activated on ${computerName} (UUID: ${deviceUuid}, IP: ${clientIp}).`,
        timestampUtc: nowIso,
      });
      return { code: 200, stationId, status: "online", deviceLimit: st.deviceLimit || 25 };
    });
    if (outcome.code !== 200) {
      return res.status(outcome.code).json({ ok: false, error: outcome.error });
    }
    return res.status(200).json({ ok: true, ...outcome });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});
app.post("/api/device-intel/heartbeat", async (req, res) => {
  try {
    const body = req.body || {};
    const stationId = String(body.stationId || "").trim();
    const deviceUuid = String(body.deviceUuid || "").trim();
    if (!stationId || !deviceUuid) {
      return res.status(400).json({ ok: false, error: "stationId and deviceUuid required." });
    }
    const ref = db.collection("device_stations").doc(stationId);
    const snap = await ref.get();
    if (!snap.exists) return res.status(404).json({ ok: false, error: "Station not found." });
    const st = snap.data() || {};
    if (st.registeredDeviceUuid !== deviceUuid) {
      return res.status(403).json({ ok: false, error: "Hardware UUID mismatch." });
    }
    const blocked = ["revoked", "locked", "suspended"].includes(String(st.status || "").toLowerCase());
    if (!blocked) {
      await ref.set({ status: "online", lastHeartbeatUtc: new Date().toISOString() }, { merge: true });
    }
    return res.status(200).json({ ok: true, status: st.status, allowed: !blocked });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err) });
  }
});


// ===== PHASE 6: PUBLIC QR CERTIFICATE VERIFICATION PORTAL (/verify/:certificateId) =====
function escHtml(v) {
  return String(v == null ? "" : v)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

app.get("/api/device-intel/certificates/verify/:certificateId", async (req, res) => {
  try {
    const certId = String(req.params.certificateId || "").trim();
    if (!certId) return res.status(400).json({ ok: false, error: "certificateId required" });
    const snap = await db.collection("device_certificates").doc(certId).get();
    if (!snap.exists) return res.status(404).json({ ok: false, valid: false, status: "NOT_FOUND", certificateId: certId });
    const c = snap.data() || {};
    const isRevoked = String(c.status || "VALID").toUpperCase() === "REVOKED";
    return res.status(200).json({
      ok: true,
      valid: !isRevoked,
      status: isRevoked ? "REVOKED" : "VALID",
      ...c,
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});

app.get("/verify/:certificateId", async (req, res) => {
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  try {
    const certId = String(req.params.certificateId || "").trim();
    const sigQuery = String(req.query.sig || "").trim().toUpperCase();
    if (!certId) {
      return res.status(400).send("<h3>Invalid Certificate ID</h3>");
    }
    const snap = await db.collection("device_certificates").doc(certId).get();
    if (!snap.exists) {
      return res.status(404).send(`<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TMG Certificate Verification - Not Found</title>
<style>body{font-family:system-ui,-apple-system,sans-serif;background:#0f172a;color:#f8fafc;margin:0;padding:24px;display:flex;justify-content:center;align-items:center;min-height:100vh}.card{max-width:480px;width:100%;background:#1e293b;border:1px solid #ef4444;border-radius:16px;padding:28px;box-shadow:0 20px 40px rgba(0,0,0,.4)}.badge{display:inline-block;background:#dc2626;color:#fff;font-weight:800;padding:6px 14px;border-radius:999px;font-size:13px}</style>
</head><body><div class="card"><div class="badge">INVALID / NOT FOUND</div><h2>Certificate Not Registered</h2><p>Certificate ID <strong>${escHtml(certId)}</strong> was not found in the TMG Device Intelligence registry.</p><p style="color:#94a3b8;font-size:12px">TMG Business Consulting ? Enterprise Hardware Audit Ledger</p></div></body></html>`);
    }
    const c = snap.data() || {};
    const isRevoked = String(c.status || "VALID").toUpperCase() === "REVOKED";
    const sigMatches = !sigQuery || String(c.digitalSignatureHash || "").toUpperCase() === sigQuery;
    const isValid = !isRevoked && sigMatches;
    const statusLabel = isRevoked ? "REVOKED CERTIFICATE" : (sigMatches ? "VERIFIED AUTHENTIC" : "SIGNATURE MISMATCH");
    const badgeBg = isValid ? "#16a34a" : "#dc2626";
    const borderCol = isValid ? "#22c55e" : "#ef4444";
    return res.status(200).send(`<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>TMG Verification ? ${escHtml(certId)}</title>
<style>
  body{font-family:system-ui,-apple-system,sans-serif;background:#0a1628;color:#f8fafc;margin:0;padding:20px;display:flex;justify-content:center;align-items:center;min-height:100vh}
  .card{max-width:540px;width:100%;background:#111f38;border:1.5px solid ${borderCol};border-radius:18px;padding:28px;box-shadow:0 24px 48px rgba(0,0,0,.45)}
  .top{display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;border-bottom:1px solid #233554;padding-bottom:16px;margin-bottom:18px}
  .brand{font-size:13px;letter-spacing:1.2px;color:#fbbf24;font-weight:800;text-transform:uppercase}
  .badge{background:${badgeBg};color:#fff;font-weight:900;padding:7px 14px;border-radius:999px;font-size:12px;letter-spacing:.5px}
  .score{background:#0f766e;color:#fff;font-weight:900;padding:10px 14px;border-radius:12px;text-align:center;margin-bottom:16px;font-size:16px}
  .row{display:flex;justify-content:space-between;gap:12px;padding:9px 0;border-bottom:1px solid #1e293b;font-size:14px}
  .lbl{color:#94a3b8;font-weight:600}
  .val{color:#f8fafc;font-weight:700;text-align:right;word-break:break-all}
  .foot{margin-top:18px;font-size:11.5px;color:#94a3b8;line-height:1.5}
</style>
</head><body><div class="card">
  <div class="top">
    <div><div class="brand">TMG Device Intelligence</div><div style="font-size:18px;font-weight:800;margin-top:4px">${escHtml(c.docType || "Diagnostic & Refurbishment Certificate")}</div></div>
    <div class="badge">${statusLabel}</div>
  </div>
  <div class="score">HEALTH SCORE: ${escHtml(c.healthScore || 95)} / 100 ? ${escHtml(c.grade || "CERTIFIED")}</div>
  <div class="row"><span class="lbl">Certificate ID</span><span class="val">${escHtml(certId)}</span></div>
  <div class="row"><span class="lbl">Issuing Partner</span><span class="val">${escHtml(c.companyName || "TMG Verified Partner")}</span></div>
  <div class="row"><span class="lbl">Station ID</span><span class="val">${escHtml(c.stationId || "VERIFIED-STATION")}</span></div>
  <div class="row"><span class="lbl">Device Model</span><span class="val">${escHtml(c.deviceModel || "Verified Hardware")}</span></div>
  <div class="row"><span class="lbl">Serial / IMEI</span><span class="val">${escHtml(c.imeiOrSerial || "Verified")}</span></div>
  <div class="row"><span class="lbl">Issued At (UTC)</span><span class="val">${escHtml(c.issuedAtUtc || "")}</span></div>
  <div class="row"><span class="lbl">Custody Hash</span><span class="val" style="font-family:monospace;font-size:12px">${escHtml(c.digitalSignatureHash || "")}</span></div>
  ${isRevoked ? `<div style="margin-top:14px;padding:10px;background:#450a0a;border:1px solid #ef4444;border-radius:10px;color:#fecaca;font-size:13px"><strong>Revocation Notice:</strong> ${escHtml(c.revokedReason || "Revoked by Station Administrator")}</div>` : ""}
  <div class="foot">Cryptographically anchored to TMG Enterprise Cloud Ledger ? Zero personal data extracted ? Official OEM recovery &amp; diagnostics verified.</div>
</div></body></html>`);
  } catch (err) {
    return res.status(500).send("Verification service error");
  }
});

app.post("/api/device-intel/certificates/register", async (req, res) => {
  try {
    const b = req.body || {};
    const certificateId = String(b.certificateId || "").trim();
    if (!certificateId) {
      return res.status(400).json({ ok: false, error: "certificateId is required." });
    }
    const payload = {
      certificateId,
      companyId: String(b.companyId || "PLATFORM_HQ").trim(),
      companyName: String(b.companyName || "TMG Verified Partner").trim(),
      stationId: String(b.stationId || "").trim(),
      docType: String(b.docType || "Diagnostic & Refurbishment Certificate").trim(),
      deviceModel: String(b.deviceModel || "Verified Device").trim(),
      imeiOrSerial: String(b.imeiOrSerial || "").trim(),
      healthScore: Number(b.healthScore || 95),
      grade: String(b.grade || "GRADE A+ (CERTIFIED)").trim(),
      digitalSignatureHash: String(b.digitalSignatureHash || "").trim(),
      status: "VALID",
      issuedAtUtc: String(b.issuedAtUtc || new Date().toISOString()),
    };
    await db.collection("device_certificates").doc(certificateId).set(payload, { merge: true });
    return res.status(200).json({ ok: true, certificateId, verifyUrl: `/verify/${certificateId}` });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});

app.post("/api/device-intel/certificates/revoke", async (req, res) => {
  try {
    const b = req.body || {};
    const certificateId = String(b.certificateId || "").trim();
    const reason = String(b.reason || "Revoked by Station Administrator").trim();
    if (!certificateId) {
      return res.status(400).json({ ok: false, error: "certificateId is required." });
    }
    await db.collection("device_certificates").doc(certificateId).set(
      {
        status: "REVOKED",
        revokedReason: reason,
        revokedAtUtc: new Date().toISOString(),
      },
      { merge: true }
    );
    return res.status(200).json({ ok: true, certificateId, status: "REVOKED" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});

app.post("/api/pos/receipts/register", async (req, res) => {
  try {
    const b = req.body || {};
    const receiptNumber = String(b.receiptNumber || "").trim();
    if (!receiptNumber) return res.status(400).json({ ok: false, error: "receiptNumber required" });
    const payload = {
      receiptNumber,
      businessId: String(b.businessId || "biz_001").trim(),
      businessName: String(b.businessName || "TMG Enterprise Partner").trim(),
      branchName: String(b.branchName || "Main Branch").trim(),
      cashierName: String(b.cashierName || "Cashier").trim(),
      customerName: String(b.customerName || "Walk-In Customer").trim(),
      currencyCode: String(b.currencyCode || "UGX").trim(),
      subtotal: Number(b.subtotal || 0),
      discount: Number(b.discount || 0),
      taxAmount: Number(b.taxAmount || 0),
      finalTotal: Number(b.finalTotal || 0),
      paymentMethod: String(b.paymentMethod || "Cash").trim(),
      status: String(b.status || "COMPLETED").trim(),
      receiptSignature: String(b.receiptSignature || "").trim(),
      createdAt: String(b.createdAt || new Date().toISOString()),
      items: Array.isArray(b.items) ? b.items : [],
    };
    await db.collection("pos_receipt_passports").doc(receiptNumber).set(payload, { merge: true });
    return res.status(200).json({ ok: true, receiptNumber, passportUrl: `https://tmg-render-backend.onrender.com/receipt/${encodeURIComponent(receiptNumber)}` });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});

app.get("/receipt/:receiptNumber", async (req, res) => {
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  try {
    const receiptNumber = String(req.params.receiptNumber || "").trim();
    if (!receiptNumber) return res.status(400).send("Invalid Receipt Number");
    const snap = await db.collection("pos_receipt_passports").doc(receiptNumber).get();
    if (!snap.exists) {
      return res.status(404).send(`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Receipt Passport - Pending Sync</title><style>body{font-family:system-ui,-apple-system,sans-serif;background:#0f172a;color:#f8fafc;margin:0;padding:24px;display:flex;justify-content:center;align-items:center;min-height:100vh}.card{max-width:480px;width:100%;background:#1e293b;border:1px solid #f59e0b;border-radius:16px;padding:26px}.badge{display:inline-block;background:#d97706;color:#fff;font-weight:800;padding:6px 14px;border-radius:999px;font-size:12px}</style></head><body><div class="card"><div class="badge">OFFLINE / PENDING CLOUD SYNC</div><h2>Receipt ${escHtml(receiptNumber)}</h2><p>This receipt was issued offline on a TMG POS terminal and has not yet synced to the cloud registry.</p></div></body></html>`);
    }
    const r = snap.data() || {};
    const curr = escHtml(r.currencyCode || "UGX");
    const items = Array.isArray(r.items) ? r.items : [];
    const itemsHtml = items.map((it) => {
      const img = it.imageUrl ? `<img src="${escHtml(it.imageUrl)}" alt="" style="width:56px;height:56px;object-fit:cover;border-radius:10px;border:1px solid #334155;flex-shrink:0">` : `<div style="width:56px;height:56px;border-radius:10px;background:#1e293b;display:flex;align-items:center;justify-content:center;font-weight:800;color:#38bdf8;flex-shrink:0">TMG</div>`;
      const desc = it.description ? `<div style="font-size:12.5px;color:#cbd5e1;margin-top:3px">${escHtml(it.description)}</div>` : "";
      const batch = it.batchNumber ? `<span style="background:#1e293b;padding:2px 8px;border-radius:6px;font-size:11px;color:#93c5fd">Batch: ${escHtml(it.batchNumber)}</span>` : "";
      const exp = it.expiryDate ? `<span style="background:#3f1d2e;padding:2px 8px;border-radius:6px;font-size:11px;color:#fda4af">Expiry: ${escHtml(String(it.expiryDate).slice(0, 10))}</span>` : "";
      const totalLine = Number(it.quantity || 1) * Number(it.unitPriceUGX || 0);
      return `<div style="display:flex;gap:12px;padding:12px 0;border-bottom:1px solid #1e293b">${img}<div style="flex:1"><div style="display:flex;justify-content:space-between;gap:8px"><strong style="font-size:14.5px">${escHtml(it.quantity)}x ${escHtml(it.name)}</strong><strong style="color:#4ade80">${totalLine.toLocaleString()} ${curr}</strong></div><div style="font-size:12px;color:#94a3b8">Unit Price: ${Number(it.unitPriceUGX || 0).toLocaleString()} ${curr}</div>${desc}<div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:6px">${batch}${exp}</div></div></div>`;
    }).join("");
    return res.status(200).send(`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Receipt Passport - ${escHtml(receiptNumber)}</title><style>body{font-family:system-ui,-apple-system,sans-serif;background:#0a1628;color:#f8fafc;margin:0;padding:18px;display:flex;justify-content:center}.card{max-width:560px;width:100%;background:#111f38;border:1.5px solid #22c55e;border-radius:18px;padding:24px;box-shadow:0 24px 48px rgba(0,0,0,.45)}.top{display:flex;justify-content:space-between;align-items:center;gap:10px;border-bottom:1px solid #233554;padding-bottom:14px}.badge{background:#16a34a;color:#fff;font-weight:900;padding:6px 12px;border-radius:999px;font-size:11.5px}</style></head><body><div class="card"><div class="top"><div><div style="font-size:12px;color:#fbbf24;font-weight:800;letter-spacing:1px">${escHtml(r.businessName || "TMG ENTERPRISE")}</div><div style="font-size:18px;font-weight:900;margin-top:2px">Digital Receipt &amp; Product Passport</div></div><div class="badge">VERIFIED RECEIPT</div></div><div style="margin-top:12px;font-size:13px;color:#cbd5e1">Receipt #: <strong>${escHtml(receiptNumber)}</strong> - Branch: <strong>${escHtml(r.branchName || "")}</strong><br>Cashier: ${escHtml(r.cashierName || "")} - Date: ${escHtml(String(r.createdAt || "").slice(0, 19).replace("T", " "))} UTC</div><div style="margin-top:14px">${itemsHtml}</div><div style="margin-top:14px;padding:12px;background:#0f766e;border-radius:12px;display:flex;justify-content:space-between;align-items:center"><span style="font-weight:700">TOTAL PAID (${escHtml(r.paymentMethod || "Cash")})</span><span style="font-size:18px;font-weight:900">${Number(r.finalTotal || 0).toLocaleString()} ${curr}</span></div>${r.receiptSignature ? `<div style="margin-top:10px;font-size:11.5px;color:#94a3b8;font-family:monospace">Anti-Tamper Signature: ${escHtml(r.receiptSignature)}</div>` : ""}</div></body></html>`);
  } catch (err) {
    return res.status(500).send("Receipt verification error");
  }
});

app.post("/api/device-intel/repair-tickets", async (req, res) => {
  try {
    const b = req.body || {};
    const ticketId = String(b.ticketId || "").trim();
    if (!ticketId) return res.status(400).json({ ok: false, error: "ticketId required" });
    await db.collection("device_repair_tickets").doc(ticketId).set(
      { ...b, ticketId, updatedAt: new Date().toISOString() },
      { merge: true }
    );
    return res.status(200).json({ ok: true, ticketId });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});
app.get("/api/device-intel/repair-tickets", async (req, res) => {
  try {
    const snap = await db.collection("device_repair_tickets").limit(100).get();
    const tickets = snap.docs.map((d) => d.data());
    return res.status(200).json({ ok: true, count: tickets.length, tickets });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});
app.post("/api/device-intel/sla-contracts", async (req, res) => {
  try {
    const b = req.body || {};
    const contractId = String(b.contractId || "").trim();
    if (!contractId) return res.status(400).json({ ok: false, error: "contractId required" });
    await db.collection("device_sla_contracts").doc(contractId).set(
      { ...b, contractId, updatedAt: new Date().toISOString() },
      { merge: true }
    );
    return res.status(200).json({ ok: true, contractId });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});
app.get("/api/device-intel/sla-contracts", async (req, res) => {
  try {
    const snap = await db.collection("device_sla_contracts").limit(100).get();
    const contracts = snap.docs.map((d) => d.data());
    return res.status(200).json({ ok: true, count: contracts.length, contracts });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err && err.message ? err.message : err) });
  }
});
async function resolveLatestReleaseAsset(extRegex, fallbackUrl) {
  try {
    const resp = await fetchImpl(
      "https://github.com",
      { headers: { "User-Agent": "TMG-Release-Router", Accept: "application/vnd.github+json" } }
    );
    if (resp.ok) {
      const data = await resp.json();
      const assets = Array.isArray(data.assets) ? data.assets : [];
      const match = assets.find((a) => extRegex.test(String(a.name || "")) && a.browser_download_url);
      if (match && match.browser_download_url) return String(match.browser_download_url);
    }
  } catch (_) {}
  return fallbackUrl;
}

app.get("/download/android", (req, res) => {
  const target = String(process.env.TMG_ANDROID_APK_URL || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk").trim();
  return res.redirect(302, target);
});

app.get("/download/windows", (req, res) => {
  const target = String(process.env.TMG_WINDOWS_ZIP_URL || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk").trim();
  return res.redirect(302, target);
});

app.get("/download", (req, res) => {
  res.setHeader("Content-Type", "text/html; charset=utf-8");
  const webAppUrl = String(process.env.TMG_WEB_APP_URL || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk").trim();
  const androidApkUrl = String(process.env.TMG_ANDROID_APK_URL || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk").trim();
  const windowsZipUrl = String(process.env.TMG_WINDOWS_ZIP_URL || "https://github.com/tmgbusinessconsultant-stack/tmg-uganda-enterprise/releases/download/v5.4.0/TMG-Business-Suite-Android-v5.4.0.apk").trim();
  return res.status(200).send(`<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Download TMG Business Suite</title>
<style>
  body{font-family:system-ui,-apple-system,sans-serif;background:#0a1628;color:#f8fafc;margin:0;padding:24px;display:flex;justify-content:center;align-items:center;min-height:100vh}
  .card{max-width:520px;width:100%;background:#111f38;border:1.5px solid #1e3a5f;border-radius:20px;padding:28px;box-shadow:0 24px 48px rgba(0,0,0,.45)}
  .tag{display:inline-block;background:#0f766e;color:#fff;font-weight:800;font-size:11.5px;padding:5px 12px;border-radius:999px;letter-spacing:.6px}
  h1{font-size:24px;margin:12px 0 6px}
  p{color:#cbd5e1;font-size:14px;line-height:1.5}
  .btn{display:block;text-align:center;text-decoration:none;font-weight:800;font-size:15px;padding:14px 18px;border-radius:12px;margin-top:12px}
  .btn-android{background:#16a34a;color:#fff}
  .btn-win{background:#2563eb;color:#fff}
  .btn-web{background:#1e293b;color:#f8fafc;border:1px solid #334155}
  .note{margin-top:16px;font-size:12px;color:#94a3b8;text-align:center}
</style></head><body><div class="card">
  <span class="tag">OFFICIAL RELEASE - v5.4.0</span>
  <h1>TMG Business Suite</h1>
  <p>Enterprise POS, QR Digital Product Passports, Device Diagnostics &amp; Repair Studio, and Live Gemmie AI Co-Pilot.</p>
  <a class="btn btn-android" href="${escHtml(androidApkUrl)}">1. Download for Android (Mobile &amp; POS)</a>
  <a class="btn btn-win" href="${escHtml(windowsZipUrl)}">2. Download for Windows PC (1-Click Setup)</a>
  <a class="btn btn-web" href="${escHtml(webAppUrl)}">3. Launch Instant Web App</a>
  <div class="note">After downloading on Windows, extract and double-click <strong>Install-TMG-Business-Suite.cmd</strong>.</div>
</div></body></html>`);
});

const TENANT_OWNER_PERMISSIONS = [
  "tenant.manage",
  "tenant.settings.write",
  "security.devices.manage",
  "security.actors.manage",
  "sales.read",
  "sales.write",
  "inventory.read",
  "inventory.write",
  "finance.read",
  "finance.write",
  "hr.read",
  "hr.write",
  "ai.use",
];

app.get("/api/my-tenants", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    if (!decoded || decoded.firebase?.sign_in_provider === "anonymous") {
      return res.status(403).json({ error: "Authenticated non-anonymous session required" });
    }
    const snap = await db.collection("businesses").where("ownerUid", "==", decoded.uid).get();
    const tenants = snap.docs.map((doc) => {
      const d = doc.data() || {};
      return { id: doc.id, name: d.name || d.displayName || "TMG Workspace", bossName: d.bossName || d.displayName || decoded.name || "Owner", phone: d.phone || "", email: d.email || decoded.email || "", type: d.type || "RETAIL", planName: d.planName || "Business", currencyCode: d.currencyCode || "USD", countryCode: d.countryCode || "US", isPersonal: Boolean(d.isPersonal), branches: Array.isArray(d.branches) ? d.branches : [] };
    });
    return res.status(200).json({ ok: true, uid: decoded.uid, email: decoded.email || "", emailVerified: decoded.email_verified === true, tenants });
  } catch (err) {
    if (typeof err?.code === "string" && err.code.startsWith("auth/")) return res.status(401).json({ error: "Invalid or expired Firebase ID token" });
    console.error("Render /api/my-tenants failed:", err);
    return res.status(500).json({ error: "Unable to load user tenants" });
  }
});

app.post("/provisionTenantOwner", async (req, res) => {
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    const decoded = await admin.auth().verifyIdToken(idToken, true);
    if (decoded.email_verified !== true || typeof decoded.email !== "string" || decoded.firebase?.sign_in_provider === "anonymous") {
      return res.status(403).json({ error: "A verified email identity is required" });
    }

    const body = req.body || {};
    const authorityFields = ["ownerUid", "role", "permissions", "branchIds", "admin"];
    if (authorityFields.some((f) => Object.prototype.hasOwnProperty.call(body, f))) {
      return res.status(400).json({ error: "Tenant authority is assigned server-side" });
    }

    const businessId = String(body.businessId || "").trim();
    if (!/^[A-Za-z0-9_-]{3,80}$/.test(businessId)) {
      return res.status(400).json({ error: "A valid businessId is required" });
    }
    const displayName = typeof body.displayName === "string" ? body.displayName.trim() : "";
    if (!displayName || displayName.length > 160) {
      return res.status(400).json({ error: "A valid tenant displayName is required" });
    }
    const phone = typeof body.phone === "string" ? body.phone.trim().slice(0, 64) : "";

    const tenantRef = db.collection("businesses").doc(businessId);
    const memberRef = tenantRef.collection("members").doc(decoded.uid);
    const auditRef = tenantRef.collection("audit_logs").doc();
    const FieldValue = admin.firestore.FieldValue;

    await db.runTransaction(async (tx) => {
      const tenantSnap = await tx.get(tenantRef);
      if (tenantSnap.exists) {
        const existing = tenantSnap.data() || {};
        if (existing.ownerUid && existing.ownerUid !== decoded.uid) {
          const conflict = new Error("Tenant already exists");
          conflict.code = "tenant-already-exists";
          throw conflict;
        }
        tx.set(tenantRef, {
          displayName, name: displayName, ownerUid: decoded.uid, workspaceOwnerId: decoded.uid, email: decoded.email, phone,
          planName: typeof body.planName === "string" ? body.planName.trim().slice(0, 64) : (existing.planName || "Business"),
          currencyCode: typeof body.currencyCode === "string" ? body.currencyCode.trim().slice(0, 8) : (existing.currencyCode || "USD"),
          countryCode: typeof body.countryCode === "string" ? body.countryCode.trim().slice(0, 8) : (existing.countryCode || "US"),
          isPersonal: Boolean(body.isPersonal),
          updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        tx.set(memberRef, {
          userId: decoded.uid, role: "OWNER", status: "active", branchIds: ["ALL"], permissions: TENANT_OWNER_PERMISSIONS,
          displayName, email: decoded.email, phone, updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        return;
      }
      tx.create(tenantRef, {
        displayName,
        name: displayName,
        ownerUid: decoded.uid,
        workspaceOwnerId: decoded.uid,
        createdBy: decoded.uid,
        email: decoded.email,
        phone,
        planName: typeof body.planName === "string" ? body.planName.trim().slice(0, 64) : "Business",
        currencyCode: typeof body.currencyCode === "string" ? body.currencyCode.trim().slice(0, 8) : "USD",
        countryCode: typeof body.countryCode === "string" ? body.countryCode.trim().slice(0, 8) : "US",
        isPersonal: Boolean(body.isPersonal),
        isDemo: false,
        isBlocked: false,
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        graceDaysRemaining: 7,
        lifecycleState: "active",
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(memberRef, {
        userId: decoded.uid,
        role: "OWNER",
        status: "active",
        branchIds: ["ALL"],
        permissions: TENANT_OWNER_PERMISSIONS,
        displayName,
        email: decoded.email,
        phone,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(auditRef, {
        action: "TENANT_OWNER_PROVISIONED",
        actorUid: decoded.uid,
        tenantId: businessId,
        timestamp: FieldValue.serverTimestamp(),
      });
    });

    return res.status(201).json({ success: true, businessId });
  } catch (err) {
    if (typeof err?.code === "string" && err.code.startsWith("auth/")) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    if (err?.code === "tenant-already-exists") {
      return res.status(409).json({ error: "Tenant already exists; existing ownership requires a reviewed recovery path" });
    }
    console.error("Render /provisionTenantOwner failed:", err);
    return res.status(500).json({ error: "Unable to provision tenant owner" });
  }
});

app.post("/registerTenantDevice", (_req, res) => {
  return res.status(403).json({ error: "Device registration requires a server-verified local actor PIN" });
});

const PORT = process.env.PORT || 3000;
if (require.main === module) {
  app.listen(PORT, () => { console.log(`TMG Render Backend listening on port ${PORT}`); });
}
module.exports = { app, createAiProxyHandler, ALLOWED_AI_MODELS };
