const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFile } = require("child_process");
const ffmpegPath = require("ffmpeg-static");
const num = (v, d, min, max) => Math.min(max, Math.max(min, Number(v) || d));
const run = (args) => new Promise((resolve, reject) => {
  execFile(ffmpegPath, args, { timeout: 180000, maxBuffer: 8 * 1024 * 1024 }, (err, _o, stderr) => {
    if (err) return reject(Object.assign(new Error(`FFmpeg failed: ${String(stderr || err.message).slice(-500)}`), { statusCode: 500 }));
    resolve(String(stderr || ""));
  });
});
async function probe(file) {
  const text = await new Promise((resolve) => {
    execFile(ffmpegPath, ["-i", file], { timeout: 30000 }, (_e, _o, stderr) => resolve(String(stderr || "")));
  });
  const m = text.match(/Duration: (\d+):(\d+):([\d.]+)/);
  const duration = m ? (+m[1]) * 3600 + (+m[2]) * 60 + (+m[3]) : 0;
  const v = text.match(/Video:.*?(\d{2,5})x(\d{2,5})/);
  return { hasAudio: /Audio:/.test(text), hasVideo: /Video:/.test(text), duration, width: v ? +v[1] : 0, height: v ? +v[2] : 0 };
}
function buildArgs(tool, input, output, o = {}, extras = [], meta = {}) {
  const base = ["-y", "-i", input];
  switch (tool) {
    case "Trim": {
      const args = ["-y", "-ss", String(num(o.startSeconds, 0, 0, 86400)), "-i", input];
      if (Number(o.durationSeconds) > 0) args.push("-t", String(num(o.durationSeconds, 0, 0, 86400)));
      return [...args, "-c", "copy", output];
    }
    case "Speed": {
      const s = num(o.speed, 1, 0.25, 4);
      if (!meta.hasAudio) return [...base, "-vf", `setpts=${1 / s}*PTS`, output];
      if (!meta.hasVideo) return [...base, "-af", `atempo=${s}`, output];
      return [...base, "-filter_complex", `[0:v]setpts=${1 / s}*PTS[v];[0:a]atempo=${s}[a]`, "-map", "[v]", "-map", "[a]", output];
    }
    case "Compress":
      return [...base, "-vf", `scale=-2:${num(o.compressHeight, 720, 144, 2160)}`, "-c:v", o.compressH265 ? "libx265" : "libx264", "-crf", String(num(o.compressCrf, 28, 0, 51)), "-c:a", "aac", output];
    case "Resize for social": {
      const w = num(o.width, 1080, 16, 3840), h = num(o.height, 1920, 16, 3840);
      return [...base, "-vf", `scale=${w}:${h}:force_original_aspect_ratio=increase,crop=${w}:${h}`, "-c:a", "copy", output];
    }
    case "Convert": return [...base, output];
    case "Extract audio": return [...base, "-vn", "-c:a", "libmp3lame", output];
    case "Remove silence":
      return [...base, "-af", "silenceremove=start_periods=1:start_threshold=-35dB:start_silence=0.3:stop_periods=-1:stop_threshold=-35dB:stop_silence=0.3", output];
    case "Remove noise": return [...base, "-af", "afftdn=nf=-25", output];
    case "Volume & loudness":
      return [...base, "-af", o.volumeMode === "mute" ? "volume=0" : o.volumeMode === "adjust" ? `volume=${num(o.volumeDb, 0, -20, 20)}dB` : "loudnorm=I=-14:TP=-1:LRA=11", output];
    case "Vocal remover": return [...base, "-af", "pan=stereo|c0=c0-c1|c1=c1-c0", output];
    case "Loop & reverse": {
      if (o.loopMode === "loop") return ["-y", "-stream_loop", String(num(o.loopCount, 2, 2, 10) - 1), "-i", input, "-c", "copy", output];
      if (o.loopMode === "pingpong") {
        const g = `[0:v]split[a][b];[b]reverse[r];[a][r]concat=n=2:v=1:a=0[v]` + (meta.hasAudio ? `;[0:a]asplit[c][d];[d]areverse[ar];[c][ar]concat=n=2:v=0:a=1[a]` : "");
        return [...base, "-filter_complex", g, "-map", "[v]", ...(meta.hasAudio ? ["-map", "[a]"] : []), output];
      }
      return [...base, ...(meta.hasVideo ? ["-vf", "reverse"] : []), ...(meta.hasAudio ? ["-af", "areverse"] : []), output];
    }
    case "Crop & rotate": {
      const f = [];
      const ratio = Number(o.cropRatio) || 0;
      if (ratio > 0) f.push(`crop='min(iw,ih*${ratio})':'min(ih,iw/${ratio})'`);
      const deg = num(o.rotateDegrees, 0, -360, 360);
      if (deg === 90) f.push("transpose=1"); else if (deg === -90) f.push("transpose=2");
      else if (deg === 180) f.push("hflip,vflip"); else if (deg) f.push(`rotate=${deg}*PI/180`);
      if (o.flipHorizontal) f.push("hflip");
      return [...base, ...(f.length ? ["-vf", f.join(",")] : []), "-c:a", "copy", output];
    }
    case "Overlay": {
      const text = String(o.overlayText || "TMG").replace(/[':]/g, " ").slice(0, 80);
      const draw = `drawtext=text='${text}':x=20:y=20:fontsize=48:fontcolor=white:box=1:boxcolor=black@0.5`;
      if (!extras[0]) return [...base, "-vf", draw, "-c:a", "copy", output];
      const pos = { "top-left": "20:20", "top-right": "main_w-overlay_w-20:20", "bottom-left": "20:main_h-overlay_h-20", center: "(main_w-overlay_w)/2:(main_h-overlay_h)/2" }[o.logoPosition] || "main_w-overlay_w-20:main_h-overlay_h-20";
      const w = meta.width > 0 ? Math.round(meta.width * num(o.logoScale, 0.2, 0.05, 1)) : 200;
      return ["-y", "-i", input, "-i", extras[0], "-filter_complex", `[1:v]scale=${w}:-1[logo];[0:v][logo]overlay=${pos},${draw}[outv]`, "-map", "[outv]", "-map", "0:a?", "-c:a", "copy", output];
    }
    case "Background music": {
      if (!extras[0]) throw Object.assign(new Error("Background music needs a music file"), { statusCode: 400 });
      const fade = o.musicFade && meta.duration > 4 ? `,afade=t=in:st=0:d=2,afade=t=out:st=${(meta.duration - 2).toFixed(1)}:d=2` : "";
      const mix = meta.hasAudio
        ? `[1:a]volume=${num(o.musicVolume, 0.3, 0, 1)}${fade}[music];[0:a][music]amix=inputs=2:duration=first:dropout_transition=0[aout]`
        : `[1:a]volume=${num(o.musicVolume, 0.3, 0, 1)}${fade}[aout]`;
      return ["-y", "-i", input, "-i", extras[0], "-filter_complex", mix, ...(meta.hasVideo ? ["-map", "0:v"] : []), "-map", "[aout]", "-c:v", "copy", "-shortest", output];
    }
    case "Blur region": {
      const boxes = (Array.isArray(o.blurBoxes) && o.blurBoxes.length ? o.blurBoxes : [[0, 0, 0.25, 0.25]]).slice(0, 8)
        .map((b) => [num(b[0], 0, 0, 0.99), num(b[1], 0, 0, 0.99), num(b[2], 0.25, 0.01, 1), num(b[3], 0.25, 0.01, 1)]);
      let g = `[0:v]split=${boxes.length + 1}[main]` + boxes.map((_, i) => `[s${i}]`).join("") + ";";
      boxes.forEach((b, i) => {
        const effect = o.blurPixelate ? "scale=iw/12:ih/12,scale=iw*12:ih*12:flags=neighbor" : `boxblur=${Math.round(num(o.blurStrength, 20, 1, 100))}`;
        g += `[s${i}]crop=iw*${b[2]}:ih*${b[3]}:iw*${b[0]}:ih*${b[1]},${effect}[b${i}];`;
      });
      let cur = "main";
      boxes.forEach((b, i) => { const out = i === boxes.length - 1 ? "outv" : `m${i}`; g += `[${cur}][b${i}]overlay=W*${b[0]}:H*${b[1]}[${out}];`; cur = out; });
      return [...base, "-filter_complex", g.replace(/;$/, ""), "-map", "[outv]", "-map", "0:a?", "-c:a", "copy", output];
    }
    case "Merge": {
      const clips = [input, ...extras];
      if (clips.length < 2) throw Object.assign(new Error("Merge needs at least 2 clips"), { statusCode: 400 });
      const w = num(o.width, 1080, 16, 3840), h = num(o.height, 1920, 16, 3840);
      let g = "";
      clips.forEach((_, i) => {
        g += `[${i}:v]scale=${w}:${h}:force_original_aspect_ratio=decrease,pad=${w}:${h}:(ow-iw)/2:(oh-ih)/2,fps=30,setsar=1[v${i}];`;
        const m = (meta.clips || [])[i] || {};
        g += m.hasAudio ? `[${i}:a]aresample=48000,asetpts=PTS-STARTPTS[a${i}];`
          : `anullsrc=channel_layout=stereo:sample_rate=48000,atrim=0:${(m.duration || 1).toFixed(3)},asetpts=PTS-STARTPTS[a${i}];`;
      });
      g += clips.map((_, i) => `[v${i}][a${i}]`).join("") + `concat=n=${clips.length}:v=1:a=1[outv][outa]`;
      return ["-y", ...clips.flatMap((c) => ["-i", c]), "-filter_complex", g, "-map", "[outv]", "-map", "[outa]", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", output];
    }
    case "Extract frames":
      return ["-y", "-ss", String(num(o.extractAtSeconds, 0, 0, 86400)), "-i", input, "-frames:v", "1", output];
    case "Make video from audio": {
      const w = num(o.width, 1080, 16, 3840), h = num(o.height, 1920, 16, 3840);
      return ["-y", "-f", "lavfi", "-i", `color=c=black:s=${w}x${h}`, "-i", input, "-shortest", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", output];
    }
    case "Subtitles": {
      if (!extras[0]) throw Object.assign(new Error("Subtitles needs an .srt file"), { statusCode: 400 });
      return ["-y", "-i", input, "-i", extras[0], "-map", "0", "-map", "1", "-c", "copy", "-c:s", "mov_text", output];
    }
    default:
      throw Object.assign(new Error(`Cloud engine does not support ${tool} yet`), { statusCode: 400 });
  }
}
async function runStudioTool({ tool, fileName, fileBase64, options, extraFiles }) {
  const extOf = (n) => { const e = path.extname(String(n || "")).toLowerCase(); if (!/^\.[a-z0-9]{2,5}$/.test(e)) throw Object.assign(new Error("Valid file extension required"), { statusCode: 400 }); return e; };
  const decode = (b64) => { const b = Buffer.from(String(b64 || ""), "base64"); if (!b.length || b.length > 50 * 1024 * 1024) throw Object.assign(new Error("Each file must be 1 byte to 50 MB for cloud processing"), { statusCode: 400 }); return b; };
  const audioTools = ["Extract audio", "Remove noise", "Volume & loudness", "Remove silence", "Vocal remover"];
  const outExt = audioTools.includes(tool) ? ".mp3" : tool === "Extract frames" ? ".jpg"
    : tool === "Convert" ? `.${String(options?.convertFormat || "mp4").replace(/[^a-z0-9]/gi, "")}` : ".mp4";
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "tmg-studio-"));
  try {
    const input = path.join(dir, `input${extOf(fileName)}`);
    fs.writeFileSync(input, decode(fileBase64));
    const extras = (Array.isArray(extraFiles) ? extraFiles.slice(0, 9) : []).map((f, i) => {
      const p = path.join(dir, `extra${i}${extOf(f.fileName)}`);
      fs.writeFileSync(p, decode(f.fileBase64));
      return p;
    });
    const meta = await probe(input);
    if (tool === "Merge") meta.clips = [meta, ...(await Promise.all(extras.map(probe)))];
    const output = path.join(dir, `output${outExt}`);
    await run(buildArgs(tool, input, output, options || {}, extras, meta));
    return { outputBase64: fs.readFileSync(output).toString("base64"), outputExt: outExt };
  } finally { try { fs.rmSync(dir, { recursive: true, force: true }); } catch (_) {} }
}
module.exports = { runStudioTool, buildArgs };
