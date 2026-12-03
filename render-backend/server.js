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
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, stripe-signature, verif-hash, x-momo-signature");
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

app.get("/health", (_req, res) => { res.status(200).json({ status: "ok", service: "tmg-render-backend", timestampUtc: new Date().toISOString() }); });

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
    return res.status(200).send(`<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>TMG Payment Confirmed</title></head><body style="font-family:sans-serif;text-align:center;padding:48px 20px;background:#f8fafc;color:#0f172a;"><h2>✅ Payment Confirmed!</h2><p>Your TMG subscription is activating automatically. Returning you to the TMG Platform...</p>${btnHtml}${redirectScript}</body></html>`);
  } catch (err) {
    return res.status(500).send(`Error: ${String(err)}`);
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
       console.log("❌ PayPal webhook FAILED verification", verifyData);
       return res.status(401).json({ error: "Invalid PayPal signature" });
     }
     console.log("✅ PayPal VERIFIED:", event.event_type, event.id);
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
    const { domain, expectedCname = "cname.tmg.africa", expectedTxt } = req.body || {};
    if (!domain) return res.status(400).json({ error: "Missing domain" });
    let cnameVerified = false; let txtVerified = false;
    try { const cnames = await dns.resolveCname(domain); cnameVerified = cnames.some((c) => c.toLowerCase().includes(expectedCname.toLowerCase())); } catch (_) {}
    try { const txtRecords = await dns.resolveTxt(domain); const flat = txtRecords.map((chunks) => chunks.join("")); txtVerified = expectedTxt ? flat.some((t) => t.includes(expectedTxt)) : false; } catch (_) {}
    return res.status(200).json({ domain, cnameVerified, txtVerified, sslStatus: cnameVerified && txtVerified ? "ACTIVE_MANAGED_SSL" : "PENDING_DNS_PROPAGATION" });
  } catch (err) { return res.status(500).json({ error: String(err) }); }
});

const ALLOWED_AI_MODELS = new Set(["gemini-2.5-flash", "gemini-2.5-flash-lite"]);
const MAX_AI_PROMPT_CHARS = 12000;
const MAX_AI_SYSTEM_CHARS = 8000;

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

      const cleanModel = String(model || "gemini-2.5-flash").trim();
      if (!ALLOWED_AI_MODELS.has(cleanModel)) {
        return res.status(400).json({ error: `Disallowed AI model: ${cleanModel}` });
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

      if (!tenantSnap.exists) {
        return res.status(404).json({ error: "Workspace not found" });
      }
      const tenantData = tenantSnap.data() || {};
      if (tenantData.isBlocked === true) {
        return res.status(403).json({ error: "Workspace is suspended" });
      }
      if (!memberSnap.exists || String((memberSnap.data() || {}).status || "active").toLowerCase() !== "active") {
        return res.status(403).json({ error: "Active tenant membership required for AI access" });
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

      const endpoint = `https://://googleapis.com{encodeURIComponent(cleanModel)}:generateContent`;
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

      const upstream = await fetchImpl(endpoint, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        body: JSON.stringify(payload),
      });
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

app.post("/api/ai-proxy", createAiProxyHandler());

const PORT = process.env.PORT || 3000;
if (require.main === module) {
  app.listen(PORT, () => { console.log(`TMG Render Backend listening on port ${PORT}`); });
}
module.exports = { app, createAiProxyHandler, ALLOWED_AI_MODELS };
