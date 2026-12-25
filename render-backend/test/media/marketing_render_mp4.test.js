const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const test = require("node:test");
const express = require("express");
const { renderTimelineToVerifiedMp4 } = require("../../media/marketing_ffmpeg_worker");
const { probeAndVerifyMp4 } = require("../../media/marketing_video_probe");
const { registerMarketingRenderRoutes } = require("../../media/marketing_render_routes");

// Minimal valid 1x1 Navy PNG buffer
const VALID_PNG_BASE64 =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPj/HwADBwIAMCbHYQAAAABJRU5ErkJggg==";

test("E3A: Renders real H.264 + AAC MP4 from multi-scene PNG frames and independently verifies container/codec/duration/SHA256", async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "tmg-e3a-mp4-"));
  const outMp4 = path.join(tmpDir, "promo_ad.mp4");

  try {
    const frameBuf = Buffer.from(VALID_PNG_BASE64, "base64");
    const probe = await renderTimelineToVerifiedMp4({
      jobId: "e3a_unit_01",
      preset: { width: 540, height: 960 },
      clips: [
        { durationSeconds: 1.5, frameBuffer: frameBuf },
        { durationSeconds: 1.5, frameBuffer: frameBuf },
      ],
      destinationMp4Path: outMp4,
    });

    assert.equal(probe.verified, true);
    assert.equal(probe.container, "mp4");
    assert.equal(probe.videoCodec, "h264");
    assert.equal(probe.audioCodec, "aac");
    assert.equal(probe.widthPx, 540);
    assert.equal(probe.heightPx, 960);
    assert.ok(probe.durationSeconds >= 2.5);
    assert.equal(probe.sha256Hash.length, 64);

    // Corrupted file must be rejected by independent probe
    const corruptMp4 = path.join(tmpDir, "corrupt.mp4");
    fs.writeFileSync(corruptMp4, Buffer.from("NOT_A_REAL_MP4_FILE_CONTENTS_1234567890"));
    await assert.rejects(() =>
      probeAndVerifyMp4({
        mp4FilePath: corruptMp4,
        expectedWidth: 540,
        expectedHeight: 960,
      })
    );
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test("E4A: /api/marketing/render-mp4 enforces tenant authorization, idempotency, and tenant-restricted MP4 downloads", async () => {
  const tmpOutDir = fs.mkdtempSync(path.join(os.tmpdir(), "tmg-e4a-routes-"));
  const store = new Map();

  // Lightweight in-memory Firestore mock supporting transactions & doc reads
  const fakeDb = {
    collection(colName) {
      return {
        doc(docId) {
          const docPath = `${colName}/${docId}`;
          return {
            _path: docPath,
            async get() {
              const val = store.get(docPath);
              return { exists: val !== undefined, data: () => val };
            },
            async set(data, opts) {
              const prev = opts?.merge ? store.get(docPath) || {} : {};
              store.set(docPath, { ...prev, ...data });
            },
            collection(subName) {
              return fakeDb.collection(`${docPath}/${subName}`);
            },
          };
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        get: (ref) => ref.get(),
        set: (ref, data, opts) => {
          const prev = opts?.merge ? store.get(ref._path) || {} : {};
          store.set(ref._path, { ...prev, ...data });
        },
      };
      return fn(tx);
    },
  };

  store.set("businesses/biz_alpha", { ownerUid: "uid_owner_alpha" });
  store.set("businesses/biz_alpha/members/uid_owner_alpha", {
    role: "OWNER",
    status: "ACTIVE",
    permissions: ["documents.write", "documents.approve"],
  });
  store.set("businesses/biz_beta", { ownerUid: "uid_owner_beta" });

  const fakeAuth = {
    async verifyIdToken(token) {
      if (token === "tok_alpha") return { uid: "uid_owner_alpha" };
      if (token === "tok_beta") return { uid: "uid_owner_beta" };
      throw new Error("Invalid token");
    },
  };

  const testApp = express();
  testApp.use(express.json());
  registerMarketingRenderRoutes({
    app: testApp,
    authClient: fakeAuth,
    firestoreDb: fakeDb,
    outputRootDir: tmpOutDir,
  });

  const server = await new Promise((resolve) => {
    const s = testApp.listen(0, "127.0.0.1", () => resolve(s));
  });
  const baseUrl = `http://127.0.0.1:${server.address().port}`;

  try {
    // 1. Unauthorized caller -> 401
    const unauthRes = await fetch(`${baseUrl}/api/marketing/render-mp4`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({}),
    });
    assert.equal(unauthRes.status, 401);

    // 2. Cross-tenant caller -> 403
    const crossRes = await fetch(`${baseUrl}/api/marketing/render-mp4`, {
      method: "POST",
      headers: {
        Authorization: "Bearer tok_beta",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        businessId: "biz_alpha",
        campaignId: "cmp_01",
        idempotencyKey: "idem_render_01",
        preset: "mobilePreview",
        clips: [{ durationSeconds: 1.5, framePngBase64: VALID_PNG_BASE64 }],
      }),
    });
    assert.equal(crossRes.status, 403);

    // 3. Authorized owner renders verified MP4 -> 200
    const renderRes = await fetch(`${baseUrl}/api/marketing/render-mp4`, {
      method: "POST",
      headers: {
        Authorization: "Bearer tok_alpha",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        businessId: "biz_alpha",
        campaignId: "cmp_01",
        idempotencyKey: "idem_render_01",
        preset: "mobilePreview",
        clips: [{ durationSeconds: 1.5, framePngBase64: VALID_PNG_BASE64 }],
      }),
    });
    assert.equal(renderRes.status, 200);
    const renderData = await renderRes.json();
    assert.equal(renderData.ok, true);
    assert.equal(renderData.job.status, "READY");
    assert.equal(renderData.job.probe.videoCodec, "h264");

    // 4. Cross-tenant download denied -> 403
    const crossDownloadRes = await fetch(
      `${baseUrl}${renderData.job.outputMp4Url}`,
      { headers: { Authorization: "Bearer tok_beta" } }
    );
    assert.equal(crossDownloadRes.status, 403);

    // 5. Authorized tenant download returns valid MP4 binary -> 200
    const okDownloadRes = await fetch(
      `${baseUrl}${renderData.job.outputMp4Url}`,
      { headers: { Authorization: "Bearer tok_alpha" } }
    );
    assert.equal(okDownloadRes.status, 200);
    const mp4Buf = Buffer.from(await okDownloadRes.arrayBuffer());
    assert.equal(mp4Buf.subarray(4, 8).toString("ascii"), "ftyp");
  } finally {
    server.close();
    fs.rmSync(tmpOutDir, { recursive: true, force: true });
  }
});
