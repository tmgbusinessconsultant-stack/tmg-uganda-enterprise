const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFile } = require("child_process");
const ffmpegPath = require("ffmpeg-static");

const num = (v, d, min, max) => Math.min(max, Math.max(min, Number(v) || d));

function buildArgs(tool, input, output, o = {}) {
  const base = ["-y", "-i", input];
  switch (tool) {
    case "Trim": {
      const args = ["-y", "-ss", String(num(o.startSeconds, 0, 0, 86400)), "-i", input];
      if (Number(o.durationSeconds) > 0) args.push("-t", String(num(o.durationSeconds, 0, 0, 86400)));
      return [...args, "-c", "copy", output];
    }
    case "Speed": {
      const s = num(o.speed, 1, 0.25, 4);
      return [...base, "-filter_complex", `[0:v]setpts=${1 / s}*PTS[v];[0:a]atempo=${s}[a]`, "-map", "[v]", "-map", "[a]", output];
    }
    case "Compress":
      return [...base, "-vf", `scale=-2:${num(o.compressHeight, 720, 144, 2160)}`, "-c:v", o.compressH265 ? "libx265" : "libx264", "-crf", String(num(o.compressCrf, 28, 0, 51)), "-c:a", "aac", output];
    case "Resize for social": {
      const w = num(o.width, 1080, 16, 3840), h = num(o.height, 1920, 16, 3840);
      return [...base, "-vf", `scale=${w}:${h}:force_original_aspect_ratio=increase,crop=${w}:${h}`, "-c:a", "copy", output];
    }
    case "Convert":
      return [...base, output];
    case "Extract audio":
      return [...base, "-vn", "-c:a", "libmp3lame", output];
    case "Remove silence":
      return [...base, "-af", "silenceremove=start_periods=1:start_threshold=-35dB:start_silence=0.3:stop_periods=-1:stop_threshold=-35dB:stop_silence=0.3", output];
    case "Remove noise":
      return [...base, "-af", "afftdn=nf=-25", output];
    case "Volume & loudness":
      return [...base, "-af", o.volumeMode === "mute" ? "volume=0" : o.volumeMode === "adjust" ? `volume=${num(o.volumeDb, 0, -20, 20)}dB` : "loudnorm=I=-14:TP=-1:LRA=11", output];
    case "Vocal remover":
      return [...base, "-af", "pan=stereo|c0=c0-c1|c1=c1-c0", output];
    case "Loop & reverse":
      if (o.loopMode === "loop") return ["-y", "-stream_loop", String(num(o.loopCount, 2, 2, 10) - 1), "-i", input, "-c", "copy", output];
      return [...base, "-vf", "reverse", "-af", "areverse", output];
    case "Crop & rotate": {
      const deg = num(o.rotateDegrees, 0, -360, 360);
      return [...base, "-vf", `rotate=${deg}*PI/180`, "-c:a", "copy", output];
    }
    default:
      throw Object.assign(new Error(`Cloud engine does not support ${tool} yet`), { statusCode: 400 });
  }
}

async function runStudioTool({ tool, fileName, fileBase64, options }) {
  const ext = path.extname(String(fileName || "")).toLowerCase();
  if (!/^\.[a-z0-9]{2,5}$/.test(ext)) throw Object.assign(new Error("Valid file extension required"), { statusCode: 400 });
  const buffer = Buffer.from(String(fileBase64 || ""), "base64");
  if (!buffer.length || buffer.length > 50 * 1024 * 1024) {
    throw Object.assign(new Error("File must be 1 byte to 50 MB for cloud processing"), { statusCode: 400 });
  }
  const audioTools = ["Extract audio", "Remove noise", "Volume & loudness", "Remove silence", "Vocal remover"];
  const outExt = audioTools.includes(tool) ? ".mp3" : tool === "Convert" ? `.${String(options?.convertFormat || "mp4").replace(/[^a-z0-9]/gi, "")}` : ".mp4";
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "tmg-studio-"));
  try {
    const input = path.join(dir, `input${ext}`);
    const output = path.join(dir, `output${outExt}`);
    fs.writeFileSync(input, buffer);
    const args = buildArgs(tool, input, output, options || {});
    await new Promise((resolve, reject) => {
      execFile(ffmpegPath, args, { timeout: 180000, maxBuffer: 4 * 1024 * 1024 }, (err, _o, stderr) => {
        if (err) return reject(Object.assign(new Error(`FFmpeg failed: ${String(stderr || err.message).slice(-500)}`), { statusCode: 500 }));
        resolve();
      });
    });
    return { outputBase64: fs.readFileSync(output).toString("base64"), outputExt: outExt };
  } finally {
    try { fs.rmSync(dir, { recursive: true, force: true }); } catch (_) {}
  }
}

module.exports = { runStudioTool, buildArgs };
