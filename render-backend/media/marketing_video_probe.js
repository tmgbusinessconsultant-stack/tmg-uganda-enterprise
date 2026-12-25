const fs = require("fs");
const crypto = require("crypto");
const { execFile } = require("child_process");
const ffmpegPath = require("ffmpeg-static");

/**
 * Independently verifies an output MP4 file for:
 *  - Non-empty ISO BMFF ('ftyp') container
 *  - H.264 ('avc1' / 'h264') video stream & AAC ('mp4a' / 'aac') audio stream
 *  - Exact expected width x height resolution
 *  - Non-zero positive duration
 *  - Canonical SHA-256 digest
 */
async function probeAndVerifyMp4({
  mp4FilePath,
  expectedWidth,
  expectedHeight,
  minDurationSeconds = 0.4,
}) {
  if (!mp4FilePath || !fs.existsSync(mp4FilePath)) {
    throw new Error("Rendered MP4 file does not exist on disk");
  }

  const fileBytes = fs.readFileSync(mp4FilePath);
  if (fileBytes.length < 256) {
    throw new Error("Rendered MP4 file is unexpectedly small or truncated");
  }

  // ISO BMFF 'ftyp' box check at bytes 4..8
  const ftypTag = fileBytes.subarray(4, 8).toString("ascii");
  if (ftypTag !== "ftyp") {
    throw new Error(`Invalid MP4 container signature: expected 'ftyp', found '${ftypTag}'`);
  }

  const stderrOutput = await new Promise((resolve, reject) => {
    execFile(
      ffmpegPath,
      ["-hide_banner", "-i", mp4FilePath],
      { timeout: 15000, maxBuffer: 1024 * 1024 },
      (_err, _stdout, stderr) => {
        // ffmpeg -i without output exits non-zero after printing stream metadata to stderr
        resolve(String(stderr || ""));
      }
    );
  });

  const durationMatch = stderrOutput.match(/Duration:\s*(\d{2}):(\d{2}):(\d{2}\.\d+)/);
  if (!durationMatch) {
    throw new Error("Independent probe could not parse MP4 duration metadata");
  }
  const durationSeconds =
    Number(durationMatch[1]) * 3600 +
    Number(durationMatch[2]) * 60 +
    Number(durationMatch[3]);
  if (!Number.isFinite(durationSeconds) || durationSeconds < minDurationSeconds) {
    throw new Error(`MP4 duration (${durationSeconds}s) below minimum (${minDurationSeconds}s)`);
  }

  const videoMatch = stderrOutput.match(/Video:\s*h264\b[^\n]*?,\s*(\d+)x(\d+)/i);
  if (!videoMatch) {
    throw new Error("Independent probe confirmed MP4 does not contain a valid H.264 video stream");
  }
  const actualWidth = Number(videoMatch[1]);
  const actualHeight = Number(videoMatch[2]);
  if (actualWidth !== expectedWidth || actualHeight !== expectedHeight) {
    throw new Error(
      `MP4 resolution mismatch: expected ${expectedWidth}x${expectedHeight}, got ${actualWidth}x${actualHeight}`
    );
  }

  const hasAacAudio = /Audio:\s*aac\b/i.test(stderrOutput);
  if (!hasAacAudio) {
    throw new Error("Independent probe confirmed MP4 is missing required AAC audio track");
  }

  const sha256Hash = crypto.createHash("sha256").update(fileBytes).digest("hex");

  return {
    verified: true,
    container: "mp4",
    videoCodec: "h264",
    audioCodec: "aac",
    widthPx: actualWidth,
    heightPx: actualHeight,
    durationSeconds: Number(durationSeconds.toFixed(2)),
    fileSizeBytes: fileBytes.length,
    sha256Hash,
  };
}

module.exports = { probeAndVerifyMp4 };
