const crypto = require("crypto");

/**
 * Controlled social provider dispatch adapter.
 * Supports deterministic staging/emulator verification without fabricating live social posts.
 */
async function dispatchToSocialProvider({
  businessId,
  campaign,
  platform,
  idempotencyKey,
  providerMode = "sandbox",
  simulateFailure = false,
}) {
  if (simulateFailure === true) {
    const err = new Error(`Simulated provider failure for ${platform}`);
    err.statusCode = 502;
    throw err;
  }

  if (providerMode !== "sandbox") {
    const err = new Error(
      `Live provider adapter "${providerMode}" is not configured with verified credentials`
    );
    err.statusCode = 501;
    throw err;
  }

  const digest = crypto
    .createHash("sha256")
    .update(`${businessId}:${campaign.campaignId}:${campaign.revision}:${platform}:${idempotencyKey}`)
    .digest("hex")
    .slice(0, 16);

  return {
    providerPublicationId: `sandbox_${platform}_${digest}`,
    providerMode: "sandbox",
  };
}

module.exports = { dispatchToSocialProvider };
