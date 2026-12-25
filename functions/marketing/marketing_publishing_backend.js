const crypto = require("crypto");
const { MarketingPublishJobRepository } = require("./marketing_publish_job_repository");
const { dispatchToSocialProvider } = require("./marketing_provider_adapter");

function computeCanonicalCampaignHash(campaign) {
  const canonical = JSON.stringify({
    businessId: String(campaign.businessId || "").trim(),
    campaignId: String(campaign.campaignId || "").trim(),
    revision: Number(campaign.revision || 1),
    title: String(campaign.title || "").trim(),
    platform: String(campaign.platform || "").trim(),
    language: String(campaign.language || "").trim(),
    objective: String(campaign.objective || "").trim(),
    durationSeconds: Number(campaign.durationSeconds || 30),
    headline: String(campaign.headline || "").trim(),
    caption: String(campaign.caption || "").trim(),
    whatsappMessage: String(campaign.whatsappMessage || "").trim(),
    callToAction: String(campaign.callToAction || "").trim(),
    scenes: Array.isArray(campaign.scenes) ? campaign.scenes : [],
    productSnapshot: campaign.productSnapshot ?? null,
  });
  return crypto.createHash("sha256").update(canonical, "utf8").digest("hex");
}

function validId(value) {
  return (
    typeof value === "string" &&
    value.trim().length > 0 &&
    value.trim().length <= 128 &&
    !value.includes("/")
  );
}

function createPublishMarketingCampaignHandler({
  admin,
  db,
  getActiveLocalActorContext,
  providerAdapter = dispatchToSocialProvider,
}) {
  const jobRepo = new MarketingPublishJobRepository(db);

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
      const platform = String(body.platform || "").trim();
      const idempotencyKey = String(body.idempotencyKey || "").trim();
      const expectedRevision = Number(body.campaignRevision);

      if (
        !validId(businessId) ||
        !validId(campaignId) ||
        !validId(platform) ||
        !validId(idempotencyKey) ||
        !Number.isInteger(expectedRevision) ||
        expectedRevision < 1
      ) {
        return res.status(400).json({
          error:
            "Valid businessId, campaignId, campaignRevision, platform, and idempotencyKey are required",
        });
      }

      // 1. Verify active local actor session, membership & non-revoked trusted device
      const actorContext = await getActiveLocalActorContext(decoded, businessId);
      const membership = actorContext?.membership;
      if (
        !membership ||
        !Array.isArray(membership.permissions) ||
        !membership.permissions.includes("documents.approve")
      ) {
        return res.status(403).json({
          error:
            "Active tenant membership with documents.approve permission is required to publish",
        });
      }

      // 2. Load authoritative server campaign document & verify approval + revision + SHA-256 hash
      const campaignRef = db
        .collection("businesses")
        .doc(businessId)
        .collection("marketing_campaigns")
        .doc(campaignId);
      const campaignSnap = await campaignRef.get();
      if (!campaignSnap.exists) {
        return res.status(404).json({ error: "Marketing campaign not found" });
      }

      const campaign = campaignSnap.data() || {};
      if (String(campaign.businessId || "").trim() !== businessId) {
        return res.status(403).json({ error: "Cross-tenant campaign access denied" });
      }
      if (String(campaign.status || "") !== "approved") {
        return res.status(409).json({
          error: "Campaign must be in approved status before publishing",
        });
      }
      if (Number(campaign.revision) !== expectedRevision) {
        return res.status(409).json({
          error: `Campaign revision mismatch: expected ${expectedRevision}, stored ${campaign.revision}`,
        });
      }
      if (
        typeof campaign.approvedByUid !== "string" ||
        campaign.approvedByUid.trim().length === 0 ||
        typeof campaign.approvedAtUtc !== "string" ||
        campaign.approvedAtUtc.trim().length === 0 ||
        typeof campaign.approvedContentHash !== "string" ||
        campaign.approvedContentHash.trim().length === 0
      ) {
        return res.status(409).json({
          error: "Campaign is missing required human approval metadata",
        });
      }

      const recomputedHash = computeCanonicalCampaignHash({
        ...campaign,
        businessId,
        campaignId,
      });
      if (campaign.approvedContentHash !== recomputedHash) {
        return res.status(409).json({
          error: "Campaign content hash mismatch: post-approval modification detected",
        });
      }

      // 3. Atomic idempotency reservation before calling provider
      const reservation = await jobRepo.reserveAtomicJob({
        businessId,
        campaignId,
        campaignRevision: expectedRevision,
        approvedContentHash: recomputedHash,
        platform,
        idempotencyKey,
        requestedByUid: decoded.uid,
      });

      if (reservation.state === "already_published") {
        return res.status(200).json({
          ok: true,
          idempotentReplay: true,
          receipt: reservation.receipt,
        });
      }

      if (reservation.state === "in_progress") {
        return res.status(409).json({
          error: "Publication request with this idempotencyKey is already in progress",
        });
      }

      // 4. Execute provider adapter outside Firestore transaction
      try {
        const providerOutcome = await providerAdapter({
          businessId,
          campaign,
          platform,
          idempotencyKey,
          providerMode: body.providerMode || "sandbox",
          simulateFailure: body.simulateFailure === true,
        });

        const providerPublicationId = String(
          providerOutcome?.providerPublicationId || ""
        ).trim();
        if (!providerPublicationId) {
          throw new Error("Provider did not return an authoritative publication ID");
        }

        const receipt = {
          businessId,
          campaignId,
          campaignRevision: expectedRevision,
          approvedContentHash: recomputedHash,
          platform,
          idempotencyKey,
          providerPublicationId,
          providerMode: String(providerOutcome.providerMode || "sandbox"),
          publishedByUid: decoded.uid,
          publishedAtUtc: new Date().toISOString(),
        };

        await jobRepo.markJobPublished({
          businessId,
          idempotencyKey,
          receipt,
        });

        return res.status(200).json({
          ok: true,
          idempotentReplay: false,
          receipt,
        });
      } catch (providerErr) {
        await jobRepo.markJobFailed({
          businessId,
          idempotencyKey,
          errorMessage: providerErr?.message || String(providerErr),
        });
        const statusCode = Number(providerErr?.statusCode) || 502;
        return res.status(statusCode).json({
          error: providerErr?.message || "Social provider publishing failed",
        });
      }
    } catch (err) {
      const statusCode = Number(err?.statusCode) || 500;
      return res.status(statusCode).json({
        error: err?.message || "Internal publishing error",
      });
    }
  };
}

module.exports = {
  createPublishMarketingCampaignHandler,
  computeCanonicalCampaignHash,
};
