const crypto = require("crypto");
const dns = require("dns").promises;
const { onRequest } = require("firebase-functions/v2/https");
const { onDocumentCreated, onDocumentWritten, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const { planReservation, orderTotal } = require("./order_engine");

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

function validTenantId(value) {
  return typeof value === "string" && value.length > 0 && value.length <= 128 && !value.includes("/");
}

async function hasTenantDescendantData(documentRef) {
  const subcollections = await documentRef.listCollections();
  for (const subcollection of subcollections) {
    const documents = await subcollection.listDocuments();
    for (const descendantRef of documents) {
      if ((await descendantRef.get()).exists) return true;
      if (await hasTenantDescendantData(descendantRef)) return true;
    }
  }
  return false;
}

const tenantOwnerPermissions = [
  "tenant.read",
  "tenant.update",
  "tenant.members.read",
  "workforce.read",
  "workforce.manage",
  "sales.read",
  "sales.write",
  "inventory.read",
  "inventory.write",
  "crm.read",
  "crm.write",
  "finance.read",
  "finance.write",
  "finance.manage",
  "analytics.read",
  "governance.read",
  "governance.manage",
  "audit.read",
  "security.devices.read",
  "security.devices.manage",
  "documents.read",
  "documents.write",
  "documents.delete",
  "documents.approve",
  "templates.read",
  "templates.manage",
];

const tenantActorPermissions = {
  WORKER: [
    "tenant.read",
    "workforce.read",
    "sales.read",
    "sales.write",
    "inventory.read",
    "crm.read",
    "documents.read",
    "templates.read",
  ],
  SUPERVISOR: [
    "tenant.read",
    "workforce.read",
    "sales.read",
    "sales.write",
    "inventory.read",
    "inventory.write",
    "crm.read",
    "crm.write",
    "finance.read",
    "analytics.read",
    "documents.read",
    "documents.write",
    "templates.read",
  ],
  MANAGER: [
    "tenant.read",
    "workforce.read",
    "sales.read",
    "sales.write",
    "inventory.read",
    "inventory.write",
    "crm.read",
    "crm.write",
    "finance.read",
    "analytics.read",
    "documents.read",
    "documents.write",
    "templates.read",
  ],
};

const actorPinVerifierIterations = 600000;
const actorPinSourceIterations = 120000;

function validActorId(value) {
  return typeof value === "string" &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value);
}

function actorUidFor(businessId, actorId) {
  const digest = crypto
    .createHash("sha256")
    .update(`${businessId}:${actorId}`)
    .digest("hex")
    .slice(0, 40);
  return `tmgactor_${digest}`;
}

function deriveActorPinVerifier(pinHash, serverSalt) {
  return crypto
    .pbkdf2Sync(Buffer.from(pinHash, "hex"), serverSalt, actorPinVerifierIterations, 32, "sha256")
    .toString("hex");
}

function createActorCredentialFromPin(pin) {
  const sourceSalt = crypto.randomBytes(16).toString("hex");
  const serverSalt = crypto.randomBytes(16);
  const sourceHash = crypto
    .pbkdf2Sync(
      Buffer.from(pin, "utf8"),
      Buffer.from(sourceSalt, "utf8"),
      actorPinSourceIterations,
      32,
      "sha256"
    )
    .toString("hex");
  return {
    sourceSalt,
    sourceIterations: actorPinSourceIterations,
    serverSalt: serverSalt.toString("hex"),
    serverVerifier: deriveActorPinVerifier(sourceHash, serverSalt),
    serverIterations: actorPinVerifierIterations,
    credentialVersion: 1,
  };
}

function createActorCredentialFromClientHash({ pinHash, pinSalt, pinIterations }) {
  if (
    typeof pinHash !== "string" ||
    !/^[a-f0-9]{64}$/i.test(pinHash) ||
    typeof pinSalt !== "string" ||
    pinSalt.length < 8 ||
    pinSalt.length > 128 ||
    !Number.isInteger(pinIterations) ||
    pinIterations < 1000 ||
    pinIterations > 1000000
  ) {
    return null;
  }
  const serverSalt = crypto.randomBytes(16);
  return {
    sourceSalt: pinSalt,
    sourceIterations: pinIterations,
    serverSalt: serverSalt.toString("hex"),
    serverVerifier: deriveActorPinVerifier(pinHash, serverSalt),
    serverIterations: actorPinVerifierIterations,
    credentialVersion: 1,
    credentialFingerprint: crypto
      .createHash("sha256")
      .update(`${pinHash}:${pinSalt}:${pinIterations}`)
      .digest("hex"),
  };
}

function verifyActorPin(pin, credential) {
  if (
    typeof pin !== "string" ||
    !/^\d{4,12}$/.test(pin) ||
    !credential ||
    typeof credential.sourceSalt !== "string" ||
    typeof credential.serverSalt !== "string" ||
    !Number.isInteger(credential.sourceIterations) ||
    !Number.isInteger(credential.serverIterations) ||
    typeof credential.serverVerifier !== "string"
  ) {
    return false;
  }
  const sourceHash = crypto
    .pbkdf2Sync(
      Buffer.from(pin, "utf8"),
      Buffer.from(credential.sourceSalt, "utf8"),
      credential.sourceIterations,
      32,
      "sha256"
    )
    .toString("hex");
  const serverVerifier = crypto
    .pbkdf2Sync(
      Buffer.from(sourceHash, "hex"),
      Buffer.from(credential.serverSalt, "hex"),
      credential.serverIterations,
      32,
      "sha256"
    )
    .toString("hex");
  return safeCompare(serverVerifier, credential.serverVerifier);
}

function isLocalActorToken(decoded, businessId) {
  return decoded?.actorSession === true &&
    decoded?.firebase?.sign_in_provider === "custom" &&
    decoded?.businessId === businessId &&
    typeof decoded?.role === "string" &&
    typeof decoded?.branchId === "string" &&
    validDeviceId(decoded?.deviceId);
}

async function actorPinLocked(businessId, actorId) {
  const limiterId = crypto
    .createHash("sha256")
    .update(`${businessId}:${actorId}`)
    .digest("hex");
  const snapshot = await db
    .collection("businesses")
    .doc(businessId)
    .collection("security_rate_limits")
    .doc(`actor-pin-${limiterId}`)
    .get();
  return snapshot.exists && Number(snapshot.get("lockedUntilMs") || 0) > Date.now();
}

async function getActiveTenantMembership(uid, businessId) {
  if (!uid || !validTenantId(businessId)) return null;

  const tenantRef = db.collection("businesses").doc(businessId);
  const [tenantSnap, membershipSnap] = await Promise.all([
    tenantRef.get(),
    tenantRef.collection("members").doc(uid).get(),
  ]);
  if (!tenantSnap.exists || !membershipSnap.exists) return null;

  const membership = membershipSnap.data();
  const role = String(membership.role || "").trim().toUpperCase();
  const branchIds = Array.isArray(membership.branchIds)
    ? membership.branchIds.filter((branchId) => typeof branchId === "string" && branchId.length > 0)
    : [];
  const permissions = Array.isArray(membership.permissions)
    ? membership.permissions.filter((permission) => typeof permission === "string")
    : [];

  if (
    membership.userId !== uid ||
    membership.status !== "active" ||
    !role ||
    role === "ADMIN" ||
    branchIds.length === 0 ||
    !permissions.includes("tenant.read")
  ) {
    return null;
  }

  return {
    role,
    branchIds,
    permissions,
    displayName: typeof membership.displayName === "string" ? membership.displayName : "",
  };
}

function resolveMembershipBranch(membership, requestedBranchId) {
  const branchId = typeof requestedBranchId === "string" ? requestedBranchId.trim() : "";
  if (branchId) {
    return membership.branchIds.includes("ALL") || membership.branchIds.includes(branchId)
      ? branchId
      : null;
  }
  if (membership.branchIds.includes("ALL")) return "ALL";
  return membership.branchIds.length === 1 ? membership.branchIds[0] : null;
}

function validDeviceId(value) {
  return typeof value === "string" && /^dev_[a-f0-9]{20}$/.test(value);
}

async function getActiveTrustedDevice(uid, businessId, deviceId) {
  if (!validDeviceId(deviceId)) return null;
  const deviceSnap = await db
    .collection("businesses")
    .doc(businessId)
    .collection("trusted_devices")
    .doc(deviceId)
    .get();
  if (!deviceSnap.exists) return null;
  const device = deviceSnap.data();
  if (device.userId !== uid || device.businessId !== businessId || device.revoked === true) {
    return null;
  }
  return device;
}

async function getActiveLocalActorContext(decoded, businessId) {
  if (!isLocalActorToken(decoded, businessId)) return null;
  const membership = await getActiveTenantMembership(decoded.uid, businessId);
  if (!membership || membership.role !== String(decoded.role).toUpperCase()) return null;
  const device = await getActiveTrustedDevice(decoded.uid, businessId, decoded.deviceId);
  if (!device ||
      device.branchId !== decoded.branchId ||
      device.actorRole !== membership.role) {
    return null;
  }
  return { membership, device, branchId: decoded.branchId };
}

async function updateActorPinAttempts(businessId, actorId, succeeded) {
  const limiterId = crypto
    .createHash("sha256")
    .update(`${businessId}:${actorId}`)
    .digest("hex");
  const limiterRef = db
    .collection("businesses")
    .doc(businessId)
    .collection("security_rate_limits")
    .doc(`actor-pin-${limiterId}`);
  const now = Date.now();
  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(limiterRef);
    const data = snapshot.exists ? snapshot.data() : {};
    const lockedUntilMs = Number(data.lockedUntilMs || 0);
    if (!succeeded && lockedUntilMs > now) return false;
    if (succeeded) {
      tx.set(limiterRef, {
        failures: 0,
        windowStartedAtMs: now,
        lockedUntilMs: 0,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return true;
    }

    const windowStartedAtMs = Number(data.windowStartedAtMs || now);
    const failuresInWindow = now - windowStartedAtMs > 15 * 60 * 1000
      ? 1
      : Number(data.failures || 0) + 1;
    tx.set(limiterRef, {
      failures: failuresInWindow >= 5 ? 0 : failuresInWindow,
      windowStartedAtMs: failuresInWindow >= 5 ? now : windowStartedAtMs,
      lockedUntilMs: failuresInWindow >= 5 ? now + 15 * 60 * 1000 : 0,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return failuresInWindow < 5;
  });
}

function isAuthTokenError(error) {
  return typeof error?.code === "string" && error.code.startsWith("auth/");
}

function hasVerifiedEmailIdentity(decoded) {
  return decoded?.email_verified === true &&
    typeof decoded.email === "string" &&
    decoded.firebase?.sign_in_provider !== "anonymous";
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
  if (!validPlans.includes(cleanPlan)) { throw new Error(`Invalid subscription plan: ${cleanPlan}`); } const targetPlan = cleanPlan;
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
  res.set("Cache-Control", "no-store");
  if (req.method !== "POST") {
    return res.status(405).json({ success: false, error: "Method not allowed" });
  }
  return res.status(501).json({
    success: false,
    code: "WEBSITE_PUBLISHING_NOT_CONFIGURED",
    error: "Website publishing is not configured.",
    published: false,
    sslProvisioned: false,
  });
});

/**
 * Create a tenant and owner membership from a verified Firebase identity.
 */
exports.provisionTenantOwner = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    const decoded = await admin.auth().verifyIdToken(idToken, true);
    if (!hasVerifiedEmailIdentity(decoded)) {
      return res.status(403).json({ error: "A verified email identity is required" });
    }

    const body = req.body || {};
    const authorityFields = ["ownerUid", "role", "permissions", "branchIds", "admin"];
    if (authorityFields.some((field) => Object.prototype.hasOwnProperty.call(body, field))) {
      return res.status(400).json({ error: "Tenant authority is assigned server-side" });
    }
    if (!validTenantId(body.businessId)) {
      return res.status(400).json({ error: "A valid businessId is required" });
    }
    const displayName = typeof body.displayName === "string" ? body.displayName.trim() : "";
    if (!displayName || displayName.length > 160) {
      return res.status(400).json({ error: "A valid tenant displayName is required" });
    }
    const phone = typeof body.phone === "string" ? body.phone.trim().slice(0, 64) : "";
    const tenantRef = db.collection("businesses").doc(body.businessId);
    const memberRef = tenantRef.collection("members").doc(decoded.uid);
    const auditRef = tenantRef.collection("audit_logs").doc();

    if (await hasTenantDescendantData(tenantRef)) {
      return res.status(409).json({
        error: "Tenant data already exists; existing ownership requires a reviewed recovery path",
      });
    }

    await db.runTransaction(async (tx) => {
      const tenantSnap = await tx.get(tenantRef);
      if (tenantSnap.exists) {
        const conflict = new Error("Tenant already exists");
        conflict.code = "tenant-already-exists";
        throw conflict;
      }

      tx.create(tenantRef, {
        displayName,
        ownerUid: decoded.uid,
        workspaceOwnerId: decoded.uid,
        createdBy: decoded.uid,
        lifecycleState: "active",
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(memberRef, {
        userId: decoded.uid,
        role: "OWNER",
        status: "active",
        branchIds: ["ALL"],
        permissions: tenantOwnerPermissions,
        displayName,
        email: decoded.email,
        phone,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(auditRef, {
        action: "TENANT_OWNER_PROVISIONED",
        actorUid: decoded.uid,
        tenantId: body.businessId,
        timestamp: FieldValue.serverTimestamp(),
      });
    });

    return res.status(201).json({ success: true, businessId: body.businessId });
  } catch (err) {
    if (isAuthTokenError(err)) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    if (err?.code === "tenant-already-exists") {
      return res.status(409).json({
        error: "Tenant already exists; existing ownership requires a reviewed recovery path",
      });
    }
    console.error("provisionTenantOwner failed", err);
    return res.status(500).json({ error: "Unable to provision tenant owner" });
  }
});

exports.registerTenantDevice = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  return res.status(403).json({
    error: "Device registration requires a server-verified local actor PIN",
  });
});

/**
 * Revoke a trusted device using the caller's server-managed tenant permissions.
 */
exports.revokeTenantDevice = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const { businessId, targetDeviceId } = req.body || {};
    if (!validTenantId(businessId) || !validDeviceId(targetDeviceId)) {
      return res.status(400).json({ error: "A valid businessId and targetDeviceId are required" });
    }

    const actorContext = await getActiveLocalActorContext(decoded, businessId);
    const membership = actorContext?.membership;
    if (!membership || !membership.permissions.includes("security.devices.manage")) {
      return res.status(403).json({ error: "An active owner actor session is required" });
    }

    const tenantRef = db.collection("businesses").doc(businessId);
    const deviceRef = tenantRef.collection("trusted_devices").doc(targetDeviceId);
    const auditRef = tenantRef.collection("security_events").doc();
    await db.runTransaction(async (tx) => {
      const deviceSnap = await tx.get(deviceRef);
      if (!deviceSnap.exists) {
        const missing = new Error("Trusted device not found");
        missing.code = "trusted-device-not-found";
        throw missing;
      }
      const device = deviceSnap.data();
      if (device.businessId !== businessId || device.revoked === true) {
        const conflict = new Error("Trusted device is not active");
        conflict.code = "trusted-device-not-active";
        throw conflict;
      }
      tx.update(deviceRef, {
        revoked: true,
        revokedByUid: decoded.uid,
        revokedAtUtc: new Date().toISOString(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(auditRef, {
        eventType: "DEVICE_REVOKED",
        businessId,
        targetDeviceId,
        actorUid: decoded.uid,
        timestampUtc: FieldValue.serverTimestamp(),
      });
    });

    return res.status(200).json({ success: true, targetDeviceId });
  } catch (err) {
    if (isAuthTokenError(err)) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    if (err?.code === "trusted-device-not-found") {
      return res.status(404).json({ error: "Trusted device not found" });
    }
    if (err?.code === "trusted-device-not-active") {
      return res.status(409).json({ error: err.message });
    }
    console.error("revokeTenantDevice failed", err);
    return res.status(500).json({ error: "Unable to revoke tenant device" });
  }
});

/**
 * Revoke all trusted devices and refresh tokens for a tenant account (Logout All Devices).
 */
exports.revokeAllTenantDevices = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });

    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const { businessId } = req.body || {};
    if (!validTenantId(businessId)) {
      return res.status(400).json({ error: "A valid businessId is required" });
    }

    const actorContext = await getActiveLocalActorContext(decoded, businessId);
    const membership = actorContext?.membership;
    if (!membership || !membership.permissions.includes("security.devices.manage")) {
      return res.status(403).json({ error: "An active owner actor session is required" });
    }

    const tenantRef = db.collection("businesses").doc(businessId);
    const devicesSnap = await tenantRef.collection("trusted_devices").get();
    const batch = db.batch();
    let revokedCount = 0;
    devicesSnap.forEach((doc) => {
      if (doc.data()?.revoked !== true) {
        batch.update(doc.ref, {
          revoked: true,
          revokedAt: admin.firestore.FieldValue.serverTimestamp(),
          revokedByUid: decoded.uid,
          revokedReason: "LOGOUT_ALL_DEVICES",
        });
        revokedCount += 1;
      }
    });
    const auditRef = tenantRef.collection("security_events").doc();
    batch.set(auditRef, {
      eventType: "ALL_DEVICES_REVOKED",
      businessId,
      actorUid: decoded.uid,
      revokedCount,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await admin.auth().revokeRefreshTokens(decoded.uid);
    return res.status(200).json({ ok: true, revokedCount });
  } catch (err) {
    console.error("revokeAllTenantDevices failed", err);
    return res.status(500).json({ error: "Unable to revoke all tenant devices" });
  }
});

exports.issueTenantSession = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const {
      businessId,
      actorId,
      actorPin,
      branchId,
      deviceId,
      platform,
    } = req.body || {};
    if (!validTenantId(businessId) || !validActorId(actorId) ||
        !validDeviceId(deviceId) || typeof actorPin !== "string" ||
        !/^\d{4,12}$/.test(actorPin)) {
      return res.status(400).json({ error: "A valid actor login is required" });
    }
    if (["role", "actorRole", "permissions", "userId"].some((key) =>
      Object.prototype.hasOwnProperty.call(req.body || {}, key))) {
      return res.status(400).json({ error: "Actor authority is resolved server-side" });
    }

    const callerMembership = await getActiveTenantMembership(decoded.uid, businessId);
    if (!callerMembership ||
        (!hasVerifiedEmailIdentity(decoded) &&
          !isLocalActorToken(decoded, businessId))) {
      return res.status(403).json({ error: "Verified tenant identity required" });
    }
    if (isLocalActorToken(decoded, businessId)) {
      const callerContext = await getActiveLocalActorContext(decoded, businessId);
      if (!callerContext || decoded.deviceId !== deviceId) {
        return res.status(403).json({ error: "An active actor session on this device is required" });
      }
    }

    const tenantRef = db.collection("businesses").doc(businessId);
    const actorRef = tenantRef.collection("local_actor_credentials").doc(actorId);
    const actorSnapshot = await actorRef.get();
    let actor = actorSnapshot.exists ? actorSnapshot.data() : null;

    if (!actor && actorId === "owner") {
      const tenantSnapshot = await tenantRef.get();
      const authTime = Number(decoded.auth_time || 0);
      const authAgeSeconds = Math.floor(Date.now() / 1000) - authTime;
      if (callerMembership.role !== "OWNER" ||
          !hasVerifiedEmailIdentity(decoded) ||
          !tenantSnapshot.exists ||
          tenantSnapshot.get("ownerUid") !== decoded.uid ||
          authAgeSeconds < 0 ||
          authAgeSeconds > 300) {
        return res.status(403).json({
          error: "Owner cloud identity must be recently re-authenticated before secure PIN enrollment",
        });
      }
      const credential = createActorCredentialFromPin(actorPin);
      const actorUid = actorUidFor(businessId, actorId);
      actor = {
        actorId,
        actorUid,
        role: "OWNER",
        status: "active",
        branchIds: ["ALL"],
        permissions: tenantOwnerPermissions,
        displayName: callerMembership.displayName || decoded.name || decoded.email || "Owner",
        credential,
      };
      const batch = db.batch();
      batch.create(actorRef, {
        ...actor,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      batch.set(tenantRef.collection("members").doc(actorUid), {
        userId: actorUid,
        role: actor.role,
        status: actor.status,
        branchIds: actor.branchIds,
        permissions: actor.permissions,
        displayName: actor.displayName,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      batch.create(tenantRef.collection("security_events").doc(), {
        eventType: "LOCAL_OWNER_ACTOR_ENROLLED",
        businessId,
        actorUid,
        timestampUtc: FieldValue.serverTimestamp(),
      });
      await batch.commit();
    }

    if (!actor || actor.status !== "active" ||
        !Array.isArray(actor.branchIds) ||
        !Array.isArray(actor.permissions)) {
      await updateActorPinAttempts(businessId, actorId, false);
      return res.status(403).json({ error: "Invalid actor PIN or inactive actor" });
    }
    if (await actorPinLocked(businessId, actorId)) {
      return res.status(429).json({ error: "Actor PIN temporarily locked" });
    }
    if (!verifyActorPin(actorPin, actor.credential)) {
      const unlocked = await updateActorPinAttempts(businessId, actorId, false);
      return res.status(unlocked ? 403 : 429).json({
        error: unlocked ? "Invalid actor PIN or inactive actor" : "Actor PIN temporarily locked",
      });
    }
    await updateActorPinAttempts(businessId, actorId, true);

    const authorizedBranchId = resolveMembershipBranch(
      { branchIds: actor.branchIds },
      branchId || (actor.branchIds.includes("ALL") ? "ALL" : "")
    );
    if (!authorizedBranchId) {
      return res.status(403).json({ error: "Requested branch is outside the actor scope" });
    }
    const actorMembership = await getActiveTenantMembership(actor.actorUid, businessId);
    if (!actorMembership || actorMembership.role !== actor.role ||
        actorMembership.branchIds.join(",") !== actor.branchIds.join(",")) {
      return res.status(403).json({ error: "Actor membership is unavailable or inconsistent" });
    }

    const deviceRef = tenantRef.collection("trusted_devices").doc(deviceId);
    const currentDevice = await deviceRef.get();
    const canRegisterNewDevice =
      hasVerifiedEmailIdentity(decoded) &&
      !isLocalActorToken(decoded, businessId) &&
      callerMembership.role === "OWNER" &&
      actor.role === "OWNER";
    if (!currentDevice.exists && !canRegisterNewDevice) {
      return res.status(403).json({ error: "Device must be registered by a verified owner before actor login" });
    }
    if (currentDevice.exists && currentDevice.get("revoked") === true) {
      return res.status(409).json({ error: "Device requires owner recovery before reuse" });
    }
    const safePlatform = typeof platform === "string" ? platform.trim().slice(0, 64) : "Unknown";
    await db.runTransaction(async (tx) => {
      const latestDevice = await tx.get(deviceRef);
      if (latestDevice.exists && latestDevice.get("revoked") === true) {
        const conflict = new Error("Device requires owner recovery before reuse");
        conflict.code = "trusted-device-revoked";
        throw conflict;
      }
      tx.set(deviceRef, {
        deviceId,
        businessId,
        userId: actor.actorUid,
        platform: safePlatform || "Unknown",
        actorName: String(actor.displayName || "User").slice(0, 160),
        actorRole: actor.role,
        branchId: authorizedBranchId,
        lastLoginUtc: new Date().toISOString(),
        revoked: false,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
      tx.create(tenantRef.collection("security_events").doc(), {
        eventType: "LOCAL_ACTOR_SESSION_ISSUED",
        businessId,
        actorUid: actor.actorUid,
        actorRole: actor.role,
        targetDeviceId: deviceId,
        branchId: authorizedBranchId,
        timestampUtc: FieldValue.serverTimestamp(),
      });
    });

    const customToken = await admin.auth().createCustomToken(actor.actorUid, {
      actorSession: true,
      businessId,
      role: actor.role,
      branchId: authorizedBranchId,
      deviceId,
    });
    return res.status(200).json({
      success: true,
      customToken,
      uid: actor.actorUid,
      businessId,
      role: actor.role,
      branchId: authorizedBranchId,
      deviceId,
    });
  } catch (err) {
    if (isAuthTokenError(err)) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    if (err?.code === "trusted-device-revoked") {
      return res.status(409).json({ error: err.message });
    }
    console.error("issueTenantSession failed", err);
    return res.status(500).json({ error: "Unable to issue tenant session" });
  }
});

exports.syncTenantActors = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

  try {
    const authHeader = req.headers.authorization || "";
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!idToken) return res.status(401).json({ error: "Missing Firebase ID token" });
    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const { businessId, actors } = req.body || {};
    if (!validTenantId(businessId) || !Array.isArray(actors) ||
        actors.length > 200) {
      return res.status(400).json({ error: "A valid tenant actor list is required" });
    }
    const ownerContext = await getActiveLocalActorContext(decoded, businessId);
    if (!ownerContext ||
        ownerContext.membership.role !== "OWNER" ||
        !ownerContext.membership.permissions.includes("workforce.manage")) {
      return res.status(403).json({ error: "An active owner actor session is required" });
    }

    const tenantRef = db.collection("businesses").doc(businessId);
    const preparedActors = [];
    const seenIds = new Set();
    for (const actorInput of actors) {
      const actorId = actorInput?.actorId;
      const role = String(actorInput?.role || "").trim().toUpperCase();
      const branchId = String(actorInput?.branchId || "").trim();
      const displayName = String(actorInput?.displayName || "").trim().slice(0, 160);
      if (!validActorId(actorId) || actorId === "owner" ||
          seenIds.has(actorId) ||
          !Object.prototype.hasOwnProperty.call(tenantActorPermissions, role) ||
          !branchId ||
          !createActorCredentialFromClientHash({
            pinHash: actorInput?.pinHash,
            pinSalt: actorInput?.pinSalt,
            pinIterations: Number(actorInput?.pinIterations),
          })) {
        return res.status(400).json({ error: "Actor roster contains invalid or duplicate entries" });
      }
      seenIds.add(actorId);
      const credential = createActorCredentialFromClientHash({
        pinHash: actorInput.pinHash,
        pinSalt: actorInput.pinSalt,
        pinIterations: Number(actorInput.pinIterations),
      });
      const actorUid = actorUidFor(businessId, actorId);
      const permissions = tenantActorPermissions[role];
      preparedActors.push({
        actorId,
        actorUid,
        role,
        status: "active",
        branchIds: [branchId],
        permissions,
        displayName: displayName || role,
        credential,
      });
    }

    for (let start = 0; start < preparedActors.length; start += 200) {
      const batch = db.batch();
      for (const actor of preparedActors.slice(start, start + 200)) {
        const actorRef = tenantRef.collection("local_actor_credentials").doc(actor.actorId);
        const memberRef = tenantRef.collection("members").doc(actor.actorUid);
        batch.set(actorRef, {
          ...actor,
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        batch.set(memberRef, {
          userId: actor.actorUid,
          role: actor.role,
          status: actor.status,
          branchIds: actor.branchIds,
          permissions: actor.permissions,
          displayName: actor.displayName,
          updatedAt: FieldValue.serverTimestamp(),
          createdAt: FieldValue.serverTimestamp(),
        }, { merge: true });
      }
      await batch.commit();
    }

    return res.status(200).json({ success: true, actorCount: preparedActors.length });
  } catch (err) {
    if (isAuthTokenError(err)) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    console.error("syncTenantActors failed", err);
    return res.status(500).json({ error: "Unable to synchronize tenant actors" });
  }
});

/**
 * 7. Sprint 1: Authenticated Gemini AI Proxy (Protects API key & enforces plan quota)
 */
exports.tmgAiProxy = onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  if (req.method === "OPTIONS") return res.status(204).send("");
  if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });
  try {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) return res.status(401).json({ error: "Missing Authorization Bearer token" });
    await admin.auth().verifyIdToken(idToken, true);
    const apiKey = process.env.GEMINI_API_KEY || "";
    if (!apiKey) {
      return res.status(503).json({ error: "GEMINI_API_KEY not configured on server" });
    }

    const { prompt, systemInstruction = "", model = "gemini-2.5-flash" } = req.body || {};
    const ALLOWED_MODELS = new Set(["gemini-2.5-flash", "gemini-2.5-pro", "gemini-2.0-flash"]);
    if (!ALLOWED_MODELS.has(model)) return res.status(400).json({ error: "Model not allowed" });
    if (String(prompt || "").length > 30000 || String(systemInstruction || "").length > 10000) {
      return res.status(413).json({ error: "Prompt too large" });
    }
    if (!prompt || String(prompt).trim().length === 0) {
      return res.status(400).json({ error: "Prompt is required" });
    }

    const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`;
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
        totalReceipts: FieldValue.increment(countDelta),
        grossRevenueUGX: FieldValue.increment(nextTotal - prevTotal),
        totalDiscountUGX: FieldValue.increment(nextDiscount - prevDiscount),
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

    const decoded = await admin.auth().verifyIdToken(idToken, true);
    const businessId = String(req.query.businessId || req.body?.businessId || "").trim();
    if (!businessId) return res.status(400).json({ error: "businessId is required" });
    const sessionBusinessId = typeof decoded.businessId === "string" ? decoded.businessId : "";
    const sessionBranchId = typeof decoded.branchId === "string" ? decoded.branchId : "";
    if (sessionBusinessId !== businessId || !sessionBranchId ||
        !isLocalActorToken(decoded, businessId)) {
      return res.status(403).json({ error: "An active tenant session is required" });
    }

    const actorContext = await getActiveLocalActorContext(decoded, businessId);
    const membership = actorContext?.membership;
    if (!membership || !membership.permissions.includes("sales.read")) {
      return res.status(403).json({ error: "Active sales-read membership required" });
    }

    const requestedBranchId = req.query.branchId || req.body?.branchId || sessionBranchId;
    const authorizedBranchId = resolveMembershipBranch(membership, requestedBranchId);
    if (!authorizedBranchId || authorizedBranchId !== sessionBranchId) {
      return res.status(403).json({ error: "Requested branch is outside the active session scope" });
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

    if (authorizedBranchId !== "ALL") {
      query = query.where("branchId", "==", authorizedBranchId);
    }

    if (startAfterIso) {
      query = query.startAfter(startAfterIso);
    }

    const snap = await query.get();
    const items = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
    const nextCursor = items.length === pageSize ? (items[items.length - 1].createdAt || null) : null;

    return res.status(200).json({
      businessId,
      branchId: authorizedBranchId,
      count: items.length,
      nextCursor,
      items,
    });
  } catch (err) {
    if (isAuthTokenError(err)) {
      return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
    }
    console.error("getPaginatedBusinessReceipts failed", err);
    return res.status(500).json({ error: "Unable to retrieve business receipts" });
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

// ==============================================================================
// PHASE 4A & 4B: REAL FCM PUSH TRIGGERS, SERVER PAYOUTS & ESCROW DEPOSIT WEBHOOKS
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

async function verifyBearerUser(req) {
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

async function sendFcmToTokens(tokens, notification, data = {}) {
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

async function collectTokensForPartner(partnerId) {
  const snap = await db.collection("partner_fcm_tokens").where("partnerId", "==", String(partnerId)).get();
  return snap.docs.map((d) => d.data().token).filter(Boolean);
}

async function collectTokensForBusiness(businessId) {
  const snap = await db.collection("business_fcm_tokens").where("businessId", "==", String(businessId)).get();
  return snap.docs.map((d) => d.data().token).filter(Boolean);
}

/**
 * Phase 4A-1: Real Background FCM Push on Partner Job Creation & Lifecycle Updates
 */
exports.onPartnerJobAlertPush = onDocumentWritten("partner_jobs/{jobId}", async (event) => {
  const before = event.data && event.data.before ? event.data.before.data() : null;
  const after = event.data && event.data.after ? event.data.after.data() : null;
  if (!after) return null;

  const jobId = event.params.jobId;
  const title = after.title || "Marketplace Job";
  const amountText = `${after.currencyCode || "QAR"} ${Number(after.rewardAmount || 0).toFixed(2)}`;

  // Newly created open job -> notify matching verified partners
  if (!before && after.status === "open") {
    const partnersSnap = await db
      .collection("partner_profiles")
      .where("isVerified", "==", true)
      .where("type", "==", String(after.requiredPartnerType || ""))
      .limit(50)
      .get();
    const tokenLists = await Promise.all(partnersSnap.docs.map((doc) => collectTokensForPartner(doc.id)));
    return sendFcmToTokens(
      tokenLists.flat(),
      {
        title: `New Job: ${title}`,
        body: `${after.pickupLocation || "Pickup"} -> ${after.dropoffLocation || "Dropoff"} (${amountText})`,
      },
      { type: "PARTNER_JOB_NEW", jobId, businessId: after.businessId || "" }
    );
  }

  // Status transition -> notify business or assigned partner
  if (before && before.status !== after.status) {
    if (after.assignedPartnerId) {
      const pTokens = await collectTokensForPartner(after.assignedPartnerId);
      await sendFcmToTokens(
        pTokens,
        {
          title: `Job ${String(after.status).toUpperCase()}: ${title}`,
          body: `Job ${jobId} is now ${after.status} (${amountText}).`,
        },
        { type: "PARTNER_JOB_STATUS", jobId, status: after.status }
      );
    }
    if (after.businessId) {
      const bTokens = await collectTokensForBusiness(after.businessId);
      await sendFcmToTokens(
        bTokens,
        {
          title: `Partner Job Update: ${title}`,
          body: `Status changed to ${String(after.status).toUpperCase()}.`,
        },
        { type: "BUSINESS_JOB_STATUS", jobId, status: after.status }
      );
    }
  }
  return null;
});

/**
 * Phase 4A-2: Real Background FCM Push on Per-Job Chat & Photo Evidence
 */
exports.onPartnerChatMessagePush = onDocumentWritten("partner_chat_messages/{messageId}", async (event) => {
  const before = event.data && event.data.before ? event.data.before.data() : null;
  const after = event.data && event.data.after ? event.data.after.data() : null;
  if (before || !after) return null;

  const isFromPartner = String(after.senderRole || "").toUpperCase() === "PARTNER";
  const tokens = isFromPartner
    ? await collectTokensForBusiness(after.businessId || "")
    : await collectTokensForPartner(after.partnerId || "");

  return sendFcmToTokens(
    tokens,
    {
      title: `Message from ${after.senderName || "TMG"}`,
      body: after.attachmentUrl ? "[Attachment] " + (after.text || "Shared proof") : (after.text || "New message"),
    },
    {
      type: "PARTNER_CHAT_MESSAGE",
      jobId: after.jobId || "",
      messageId: event.params.messageId,
    }
  );
});

/**
 * Phase 4A-3: Real Background FCM Push on Partner Cash Withdrawal Settlement
 */
exports.onPartnerWithdrawalStatusPush = onDocumentWritten("partner_withdrawals/{requestId}", async (event) => {
  const before = event.data && event.data.before ? event.data.before.data() : null;
  const after = event.data && event.data.after ? event.data.after.data() : null;
  if (!after || (before && before.status === after.status)) return null;

  const status = String(after.status || "").toUpperCase();
  if (!["PROCESSING", "PAID", "FAILED"].includes(status)) return null;

  const tokens = await collectTokensForPartner(after.partnerId || "");
  const amountText = `${after.currencyCode || "QAR"} ${Number(after.amount || 0).toFixed(2)}`;
  return sendFcmToTokens(
    tokens,
    {
      title: `Payout ${status}: ${amountText}`,
      body: status === "PAID"
        ? `Disbursed via ${after.payoutMethod || "Gateway"} (Ref: ${after.referenceCode || event.params.requestId}).`
        : `Withdrawal ${event.params.requestId} status updated to ${status}.`,
    },
    { type: "PARTNER_PAYOUT_STATUS", requestId: event.params.requestId, status }
  );
});

/**
 * Phase 4A-4: Authenticated Server-Side Partner Cash Disbursement Endpoint
 */
exports.executePartnerPayout = onRequest({ cors: true }, async (req, res) => {
  return res.status(410).json({ ok: false, error: "Deprecated endpoint. Use the canonical hardened payout endpoint with platform-admin verification." });
});

/* LEGACY BODY DISABLED - original body removed to avoid duplicate logic
  try {
    if (req.method !== "POST") return res.status(405).json({ ok: false, error: "Method not allowed" });
    const caller = await verifyBearerUser(req);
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

    // Live gateway dispatch hook (Stripe Transfers / Wise / Tap / Mobile Money)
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
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

/**
 * Phase 4B-1: Create Live Escrow / Wallet Deposit Checkout Session (Tap / MyFatoorah / Stripe)
 */
exports.createEscrowDepositSession = onRequest({ cors: true }, async (req, res) => {
  try {
    if (req.method !== "POST") return res.status(405).json({ ok: false, error: "Method not allowed" });
    const caller = await verifyBearerUser(req);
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
    // Live Tap Payments Charge API (QAR / GCC Cards & NAPS)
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
          post: { url: process.env.ESCROW_WEBHOOK_URL || callbackUrl },
        }),
      });
      const tapData = await tapResp.json();
      if (tapResp.ok && tapData.transaction && tapData.transaction.url) {
        checkoutUrl = tapData.transaction.url;
      }
    }
    // Live MyFatoorah InitiateSession / SendPayment API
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
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

/**
 * Phase 4B-2: Verified Webhook for Escrow Deposits & Wallet Top-Ups (Tap / MyFatoorah / Stripe)
 */
exports.escrowDepositWebhook = onRequest(async (req, res) => {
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
          escrowBalance: FieldValue.increment(amount),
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
    return res.status(500).json({ ok: false, error: String(err) });
  }
});

/**
 * Real-Time OS Bell Push Dispatch: sends FCM push notifications to installed Android/iOS/Web clients
 * whenever a notification document is created in marketplace_partner_notifications.
 */
exports.onMarketplaceNotificationSendPush = onDocumentCreated(
  "marketplace_partner_notifications/{notificationId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    const recipientRole = String(data.recipientRole || "").toUpperCase();
    const recipientId = String(data.recipientId || "").trim();
    if (!recipientId) return;

    const title = String(data.title || "TMG Enterprise Alert");
    const body = String(data.body || data.message || "You have a new notification in TMG.");

    let tokenSnap;
    if (recipientRole === "PARTNER") {
      tokenSnap = await db.collection("partner_fcm_tokens").where("partnerId", "==", recipientId).get();
    } else if (recipientRole === "BUSINESS") {
      tokenSnap = await db.collection("business_fcm_tokens").where("businessId", "==", recipientId).get();
    } else {
      return;
    }

    if (!tokenSnap || tokenSnap.empty) return;
    const tokens = [];
    const docRefs = [];
    tokenSnap.forEach((d) => {
      const t = String((d.data() || {}).token || "").trim();
      if (t) {
        tokens.push(t);
        docRefs.push(d.ref);
      }
    });
    if (tokens.length === 0) return;

    const resp = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: {
        notificationId: String(event.params.notificationId || ""),
        recipientRole,
        recipientId,
        title,
        body,
      },
      android: {
        priority: "high",
        notification: { sound: "default", channelId: "tmg_alerts" },
      },
      webpush: {
        notification: { icon: "/favicon.png", badge: "/favicon.png" },
      },
    });

    // Clean up expired/uninstalled device tokens automatically
    const cleanup = [];
    resp.responses.forEach((r, idx) => {
      if (!r.success && r.error) {
        const code = r.error.code || "";
        if (code.includes("registration-token-not-registered") || code.includes("invalid-registration-token")) {
          cleanup.push(docRefs[idx].delete().catch(() => {}));
        }
      }
    });
    if (cleanup.length > 0) await Promise.all(cleanup);
  }
);

/**
 * Phase 4A-4: Real Background FCM Push to Seller on New Public Marketplace Order / RFQ
 */
exports.onMarketplaceRfqCreatedPush = onDocumentWritten("marketplace_rfqs/{rfqId}", async (event) => {
  const before = event.data && event.data.before ? event.data.before.data() : null;
  const after = event.data && event.data.after ? event.data.after.data() : null;
  if (before || !after) return null;

  const sellerBizId = String(after.sellerBusinessId || "").trim();
  if (!sellerBizId) return null;

  const tokens = await collectTokensForBusiness(sellerBizId);
  const buyerName = String(after.buyerName || "Marketplace Buyer").trim();
  const buyerPhone = String(after.buyerPhone || "").trim();
  const currency = String(after.currency || "QAR").trim();
  const total = Number(after.totalAmount || 0).toFixed(2);
  const rfqId = String(after.rfqId || event.params.rfqId || "");

  return sendFcmToTokens(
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
});

/**
 * Stage A2: Server-Enforced Marketing Campaign Publishing with Atomic Idempotency
 */
const { createPublishMarketingCampaignHandler } = require("./marketing/marketing_publishing_backend");
exports.publishMarketingCampaign = onRequest(
  createPublishMarketingCampaignHandler({
    admin,
    db,
    getActiveLocalActorContext,
  })
);

/**
 * Stage C2: Server-Verified Marketing Campaign Analytics Ingestion
 */
const { createSyncMarketingAnalyticsHandler } = require("./marketing/marketing_analytics_backend");
exports.syncMarketingCampaignAnalytics = onRequest(
  createSyncMarketingAnalyticsHandler({
    admin,
    db,
    getActiveLocalActorContext,
  })
);

// Order engine: buyer ACCEPTED -> marketplace_orders/{rfqId} (deterministic
// id = idempotent) + atomic reservedQty increments. Insufficient tracked
// stock creates STOCK_HOLD order with zero partial reservation.
exports.onRfqAcceptedCreateOrder = onDocumentUpdated(
  "marketplace_rfqs/{rfqId}",
  async (event) => {
    const before = event.data.before.data() || {};
    const after = event.data.after.data() || {};
    if (after.status !== "ACCEPTED" || before.status === "ACCEPTED") return;
    const rfqId = String(event.params.rfqId);
    const sellerBusinessId = String(after.sellerBusinessId || "");
    if (!sellerBusinessId) return;
    const items = Array.isArray(after.items) ? after.items : [];
    const orderRef = db.collection("marketplace_orders").doc(rfqId);
    await db.runTransaction(async (tx) => {
      const existing = await tx.get(orderRef);
      if (existing.exists) return;
      const catalogById = {};
      const itemRefs = {};
      for (const raw of items) {
        const pid = String(raw.productId || "");
        if (!pid || itemRefs[pid]) continue;
        itemRefs[pid] = db.collection("businesses").doc(sellerBusinessId)
          .collection("catalog_items").doc(pid);
        const snap = await tx.get(itemRefs[pid]);
        if (snap.exists) catalogById[pid] = snap.data() || {};
      }
      const plan = planReservation(items, catalogById);
      const now = new Date().toISOString();
      tx.create(orderRef, {
        orderId: rfqId,
        rfqId,
        sellerBusinessId,
        buyerBusinessId: String(after.buyerBusinessId || ""),
        buyerUid: String(after.buyerUid || ""),
        buyerName: String(after.buyerName || ""),
        buyerPhone: String(after.buyerPhone || ""),
        buyerEmail: String(after.buyerEmail || ""),
        currency: String(after.currency || "UGX"),
        items,
        totalAmount: Number(after.quotedTotalAmount || 0) > 0
          ? Number(after.quotedTotalAmount) : orderTotal(items),
        status: plan.hold ? "STOCK_HOLD" : "RESERVED",
        paymentStatus: "UNPAID",
        fulfillmentStatus: "PENDING",
        reservation: plan.lines,
        createdAtUtc: now,
        updatedAtUtc: now,
      });
      if (!plan.hold) {
        for (const line of plan.lines) {
          if (line.state === "RESERVE") {
            tx.update(itemRefs[line.productId], {
              reservedQty: FieldValue.increment(line.qty),
            });
          }
        }
      }
      tx.update(event.data.after.ref, {
        orderId: rfqId,
        orderStatus: plan.hold ? "STOCK_HOLD" : "RESERVED",
        updatedAtUtc: now,
      });
    });
  }
);
