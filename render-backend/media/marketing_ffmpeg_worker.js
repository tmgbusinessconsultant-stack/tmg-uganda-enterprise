const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFile } = require("child_process");
const ffmpegPath = require("ffmpeg-static");
const { probeAndVerifyMp4 } = require("./marketing_video_probe");

function runFfmpeg(args, cwd) {
  return new Promise((resolve, reject) => {
    execFile(
      ffmpegPath,
      args,
      { cwd, timeout: 60000, maxBuffer: 4 * 1024 * 1024 },
      (err, stdout, stderr) => {
        if (err) {
          const detail = String(stderr || err.message || err).slice(-600);
          return reject(new Error(`FFmpeg encoding failed: ${detail}`));
        }
        resolve({ stdout, stderr });
      }
    );
  });
}

/**
 * Renders validated scene PNG frames into a real H.264 + AAC .mp4 video file inside
 * an isolated temporary working directory, verifies the output via probeAndVerifyMp4,
 * copies the verified MP4 to destinationMp4Path, and cleans up temporary files.
 */
async function renderTimelineToVerifiedMp4({
  jobId,
  preset,
  clips,
  destinationMp4Path,
}) {
  const safeJob = String(jobId || "job").replace(/[^a-zA-Z0-9_-]/g, "_");
  const workDir = fs.mkdtempSync(path.join(os.tmpdir(), `tmg-render-${safeJob}-`));

  try {
    const concatLines = [];
    for (let i = 0; i < clips.length; i++) {
      const frameFile = path.join(workDir, `frame_${String(i).padStart(3, "0")}.png`);
      fs.writeFileSync(frameFile, clips[i].frameBuffer);
      concatLines.push(`file '${frameFile.replace(/\\/g, "/")}'`);
      concatLines.push(`duration ${clips[i].durationSeconds.toFixed(3)}`);
    }
    // FFmpeg concat demuxer requires repeating the last frame path
    const lastFrame = path.join(
      workDir,
      `frame_${String(clips.length - 1).padStart(3, "0")}.png`
    );
    concatLines.push(`file '${lastFrame.replace(/\\/g, "/")}'`);

    const concatListPath = path.join(workDir, "timeline_concat.txt");
    fs.writeFileSync(concatListPath, concatLines.join("\n") + "\n", "utf8");

    const stagedMp4 = path.join(workDir, "rendered_output.mp4");
    const totalDuration = clips.reduce((sum, c) => sum + c.durationSeconds, 0);
    const vfScale = `scale=${preset.width}:${preset.height}:force_original_aspect_ratio=decrease,pad=${preset.width}:${preset.height}:(ow-iw)/2:(oh-ih)/2:color=#0A192F,format=yuv420p`;

    const ffmpegArgs = [
      "-y",
      "-protocol_whitelist",
      "file,pipe",
      "-f",
      "concat",
      "-safe",
      "0",
      "-i",
      concatListPath,
      "-f",
      "lavfi",
      "-t",
      totalDuration.toFixed(3),
      "-i",
      "anullsrc=channel_layout=stereo:sample_rate=44100",
      "-vf",
      vfScale,
      "-c:v",
      "libx264",
      "-preset",
      "veryfast",
      "-crf",
      "23",
      "-r",
      "24",
      "-c:a",
      "aac",
      "-b:a",
      "128k",
      "-shortest",
      "-movflags",
      "+faststart",
      stagedMp4,
    ];

    await runFfmpeg(ffmpegArgs, workDir);

    const probeResult = await probeAndVerifyMp4({
      mp4FilePath: stagedMp4,
      expectedWidth: preset.width,
      expectedHeight: preset.height,
      minDurationSeconds: Math.max(0.4, totalDuration - 0.5),
    });

    fs.mkdirSync(path.dirname(destinationMp4Path), { recursive: true });
    fs.copyFileSync(stagedMp4, destinationMp4Path);

    return probeResult;
  } finally {
    try {
      fs.rmSync(workDir, { recursive: true, force: true });
    } catch (_) {}
  }
}

module.exports = { renderTimelineToVerifiedMp4 };
