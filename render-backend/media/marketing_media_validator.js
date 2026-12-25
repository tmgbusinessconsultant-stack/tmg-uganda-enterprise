const PRESETS = {
  vertical9x16: { width: 1080, height: 1920, label: "Vertical 9:16" },
  square1x1: { width: 1080, height: 1080, label: "Square 1:1" },
  landscape16x9: { width: 1920, height: 1080, label: "Landscape 16:9" },
  mobilePreview: { width: 540, height: 960, label: "Mobile Preview 9:16" },
};

const MAX_CLIPS = 20;
const MAX_TOTAL_DURATION_SECONDS = 90;
const MAX_FRAME_BYTES = 10 * 1024 * 1024; // 10 MB per PNG frame

function hasPngHeader(buf) {
  return (
    Buffer.isBuffer(buf) &&
    buf.length >= 8 &&
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47
  );
}

function validateRenderRequest(body) {
  const businessId = String(body?.businessId || "").trim();
  const campaignId = String(body?.campaignId || "").trim();
  const idempotencyKey = String(body?.idempotencyKey || "").trim();
  const presetKey = String(body?.preset || "vertical9x16").trim();

  if (!/^[a-zA-Z0-9_-]{3,128}$/.test(businessId)) {
    const err = new Error("Invalid businessId");
    err.statusCode = 400;
    throw err;
  }
  if (!/^[a-zA-Z0-9_-]{3,128}$/.test(campaignId)) {
    const err = new Error("Invalid campaignId");
    err.statusCode = 400;
    throw err;
  }
  if (!/^[a-zA-Z0-9_-]{3,128}$/.test(idempotencyKey)) {
    const err = new Error("Invalid idempotencyKey");
    err.statusCode = 400;
    throw err;
  }

  const preset = PRESETS[presetKey];
  if (!preset) {
    const err = new Error(`Unsupported render preset: ${presetKey}`);
    err.statusCode = 400;
    throw err;
  }

  const rawClips = Array.isArray(body?.clips) ? body.clips : [];
  if (rawClips.length === 0 || rawClips.length > MAX_CLIPS) {
    const err = new Error(`Render timeline must include between 1 and ${MAX_CLIPS} clips`);
    err.statusCode = 400;
    throw err;
  }

  let totalDurationSec = 0;
  const validatedClips = rawClips.map((clip, idx) => {
    const durationSec = Number(clip?.durationSeconds);
    if (!Number.isFinite(durationSec) || durationSec < 0.5 || durationSec > 60) {
      const err = new Error(`Clip ${idx + 1} has invalid durationSeconds`);
      err.statusCode = 400;
      throw err;
    }
    totalDurationSec += durationSec;
    if (totalDurationSec > MAX_TOTAL_DURATION_SECONDS) {
      const err = new Error(`Total video duration exceeds ${MAX_TOTAL_DURATION_SECONDS}s limit`);
      err.statusCode = 400;
      throw err;
    }

    const frameBase64 = String(clip?.framePngBase64 || "").trim();
    if (!frameBase64) {
      const err = new Error(`Clip ${idx + 1} is missing framePngBase64`);
      err.statusCode = 400;
      throw err;
    }
    const frameBuffer = Buffer.from(frameBase64, "base64");
    if (frameBuffer.length === 0 || frameBuffer.length > MAX_FRAME_BYTES) {
      const err = new Error(`Clip ${idx + 1} frame exceeds size limit`);
      err.statusCode = 400;
      throw err;
    }
    if (!hasPngHeader(frameBuffer)) {
      const err = new Error(`Clip ${idx + 1} frame failed PNG magic-header validation`);
      err.statusCode = 400;
      throw err;
    }

    return {
      index: idx,
      durationSeconds: durationSec,
      frameBuffer,
      captionText: String(clip?.captionText || "").slice(0, 200),
    };
  });

  return {
    businessId,
    campaignId,
    idempotencyKey,
    presetKey,
    preset,
    totalDurationSeconds: totalDurationSec,
    clips: validatedClips,
  };
}

module.exports = { PRESETS, validateRenderRequest, hasPngHeader };
