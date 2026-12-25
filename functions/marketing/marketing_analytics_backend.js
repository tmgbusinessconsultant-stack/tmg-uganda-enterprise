const { FieldValue } = require("firebase-admin/firestore");

function validId(value) {
  return (
    typeof value === "string" &&
    value.trim().length > 0 &&
    value.trim().length <= 128 &&
    !value.includes("/")
  );
}

function validateOptionalNonNegativeInt(val, name) {
  if (val === undefined || val === null) return null;
  if (typeof val !== "number" || !Number.isFinite(val) || !Number.isInteger(val) || val < 0) {
    const err = new Error(`Invalid non-negative integer metric: ${name}`);
    err.statusCode = 400;
    throw err;
  }
  return val;
}

function validateOptionalNonNegativeNumber(val, name) {
  if (val === undefined || val === null) return null;
  if (typeof val !== "number" || !Number.isFinite(val) || val < 0) {
    const err = new Error(`Invalid non-negative numeric metric: ${name}`);
    err.statusCode = 400;
    throw err;
  }
  return val;
}

async function defaultAnalyticsProviderFetcher({
  businessId,
  campaignId,
  publication,
  telemetryOverride = null,
}) {
  if (telemetryOverride && typeof telemetryOverride === "object") {
    return telemetryOverride;
  }
  if (publication.providerMode === "sandbox") {
    return {
      verifiedDataSource: `Sandbox Telemetry (${publication.platform})`,
      impressions: 0,
      reach: 0,
      clicks: 0,
      engagement: 0,
      leads: 0,
      conversions: 0,
      adSpend: 0,
      attributedRevenue: 0,
      currency: "USD",
    };
  }
  const err = new Error(
    `Live analytics provider "${publication.providerMode}" is not configured with verified credentials`
  );
  err.statusCode = 501;
  throw err;
}

function createSyncMarketingAnalyticsHandler({
  admin,
  db,
  getActiveLocalActorContext,
  telemetryFetcher = defaultAnalyticsProviderFetcher,
}) {
  return async (req, res) => {
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") {
      return res.status(405).json({ error: "Method not allowed" });
    }

    try {
      const authHeader = String(req.headers.authorization || "");
      const idToken = authHeader.startsWith("Bearer ")
        ? authHeader.slice(7).trim()
        : "";
      if (!idToken) {
        return res.status(401).json({ error: "Missing Firebase ID token" });
      }

      let decoded;
      try {
        decoded = await admin.auth().verifyIdToken(idToken, true);
      } catch (_) {
        return res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
      }

      const body = req.body || {};
      const businessId = String(body.businessId || "").trim();
      const campaignId = String(body.campaignId || "").trim();
      const publicationId = String(body.publicationId || "").trim();

      if (!validId(businessId) || !validId(campaignId) || !validId(publicationId)) {
        return res.status(400).json({
          error: "Valid businessId, campaignId, and publicationId are required",
        });
      }

      // 1. Verify active local actor session & analytics/document read permission
      const actorContext = await getActiveLocalActorContext(decoded, businessId);
      const membership = actorContext?.membership;
      const canReadAnalytics =
        membership &&
        Array.isArray(membership.permissions) &&
        (membership.permissions.includes("analytics.read") ||
          membership.permissions.includes("documents.read"));
      if (!canReadAnalytics) {
        return res.status(403).json({
          error: "Active tenant membership with analytics.read or documents.read permission is required",
        });
      }

      // 2. Independently verify server-written publication receipt
      const pubRef = db
        .collection("businesses")
        .doc(businessId)
        .collection("marketing_publications")
        .doc(publicationId);
      const pubSnap = await pubRef.get();
      if (!pubSnap.exists) {
        return res.status(404).json({
          error: "Server-verified publication receipt not found",
        });
      }

      const publication = pubSnap.data() || {};
      if (
        publication.serverVerified !== true ||
        String(publication.businessId || "").trim() !== businessId ||
        String(publication.campaignId || "").trim() !== campaignId ||
        typeof publication.providerPublicationId !== "string" ||
        publication.providerPublicationId.trim().length === 0
      ) {
        return res.status(409).json({
          error: "Publication receipt is unverified or does not match campaign",
        });
      }

      // 3. Fetch & validate provider telemetry
      const rawTelemetry = await telemetryFetcher({
        businessId,
        campaignId,
        publication,
        telemetryOverride: body.telemetryOverride || null,
      });

      const verifiedDataSource = String(rawTelemetry?.verifiedDataSource || "").trim();
      const currency = String(rawTelemetry?.currency || "USD").trim().toUpperCase();
      if (!verifiedDataSource || !/^[A-Z]{3}$/.test(currency)) {
        return res.status(502).json({
          error: "Provider telemetry missing verifiedDataSource or valid ISO currency",
        });
      }

      const validatedRecord = {
        businessId,
        campaignId,
        publicationId,
        providerReceiptId: publication.providerPublicationId.trim(),
        verifiedDataSource,
        serverVerified: true,
        impressions: validateOptionalNonNegativeInt(rawTelemetry.impressions, "impressions"),
        reach: validateOptionalNonNegativeInt(rawTelemetry.reach, "reach"),
        clicks: validateOptionalNonNegativeInt(rawTelemetry.clicks, "clicks"),
        engagement: validateOptionalNonNegativeInt(rawTelemetry.engagement, "engagement"),
        leads: validateOptionalNonNegativeInt(rawTelemetry.leads, "leads"),
        conversions: validateOptionalNonNegativeInt(rawTelemetry.conversions, "conversions"),
        adSpend: validateOptionalNonNegativeNumber(rawTelemetry.adSpend, "adSpend"),
        attributedRevenue: validateOptionalNonNegativeNumber(
          rawTelemetry.attributedRevenue,
          "attributedRevenue"
        ),
        currency,
        syncedByUid: decoded.uid,
        syncedAtUtc: new Date().toISOString(),
        persistedAt: FieldValue.serverTimestamp(),
      };

      const analyticsRef = db
        .collection("businesses")
        .doc(businessId)
        .collection("marketing_analytics")
        .doc(campaignId);
      await analyticsRef.set(validatedRecord);

      const { persistedAt, ...clientPayload } = validatedRecord;
      return res.status(200).json({
        ok: true,
        metrics: clientPayload,
      });
    } catch (err) {
      const statusCode = Number(err?.statusCode) || 500;
      return res.status(statusCode).json({
        error: err?.message || "Internal analytics ingestion error",
      });
    }
  };
}

module.exports = { createSyncMarketingAnalyticsHandler };
