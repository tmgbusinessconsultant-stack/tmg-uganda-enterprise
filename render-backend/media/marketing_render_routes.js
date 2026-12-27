const fs = require("fs");
const os = require("os");
const path = require("path");
const { validateRenderRequest } = require("./marketing_media_validator");
const { renderTimelineToVerifiedMp4 } = require("./marketing_ffmpeg_worker");
const { runStudioTool } = require("./marketing_studio_tool");
const admin = require("firebase-admin");

function registerMarketingRenderRoutes({
  app,
  authClient,
  firestoreDb,
  outputRootDir = path.join(os.tmpdir(), "tmg-verified-mp4-outputs"),
}) {
  async function authorizeTenantMember(req, res, businessId) {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) {
      res.status(401).json({ error: "Missing Firebase ID token" });
      return null;
    }
    let decoded;
    try {
      decoded = await authClient.verifyIdToken(idToken, true);
    } catch (_) {
      res.status(401).json({ error: "Invalid or revoked Firebase ID token" });
      return null;
    }

    const uid = String(decoded.uid || "").trim();
    const tenantRef = firestoreDb.collection("businesses").doc(businessId);
    const [tenantSnap, memberSnap] = await Promise.all([
      tenantRef.get(),
      tenantRef.collection("members").doc(uid).get(),
    ]);
    if (!tenantSnap.exists) {
      res.status(404).json({ error: "Workspace not found" });
      return null;
    }
    const tenantData = tenantSnap.data() || {};
    const memberData = memberSnap.exists ? (memberSnap.data() || {}) : {};
    const status = String(memberData.status || "").trim().toUpperCase();
    const role = String(memberData.role || "").trim().toUpperCase();
    const perms = Array.isArray(memberData.permissions) ? memberData.permissions.map(String) : [];

    const allowed =
      String(tenantData.ownerUid || "") === uid ||
      (memberSnap.exists &&
        (status === "ACTIVE" || status === "") &&
        (["OWNER", "BOSS", "MANAGER", "PERSONAL"].includes(role) ||
          perms.includes("documents.write") ||
          perms.includes("documents.approve")));

    if (!allowed) {
      res.status(403).json({ error: "Authorized tenant membership required for video rendering" });
      return null;
    }
    return { decoded, uid, tenantRef };
  }

  app.post("/api/marketing/render-mp4", async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      if (!authHeader.startsWith("Bearer ") || !authHeader.slice(7).trim()) {
        return res.status(401).json({ error: "Missing Firebase ID token" });
      }
      const validated = validateRenderRequest(req.body || {});
      const authCtx = await authorizeTenantMember(req, res, validated.businessId);
      if (!authCtx) return;

      const jobId = `mp4_${validated.idempotencyKey}`;
      const jobRef = authCtx.tenantRef.collection("marketing_render_jobs").doc(jobId);

      // Atomic idempotency reservation
      const reservation = await firestoreDb.runTransaction(async (tx) => {
        const snap = await tx.get(jobRef);
        if (snap.exists) {
          const existing = snap.data() || {};
          if (existing.campaignId !== validated.campaignId || existing.preset !== validated.presetKey) {
            const conflict = new Error("Idempotency key already bound to a different render job");
            conflict.statusCode = 409;
            throw conflict;
          }
          if (existing.status === "READY") {
            return { state: "already_ready", job: existing };
          }
          if (existing.status === "RENDERING") {
            return { state: "in_progress", job: existing };
          }
        }
        const jobDoc = {
          jobId,
          businessId: validated.businessId,
          campaignId: validated.campaignId,
          preset: validated.presetKey,
          status: "RENDERING",
          requestedByUid: authCtx.uid,
          createdAtUtc: new Date().toISOString(),
        };
        tx.set(jobRef, jobDoc);
        return { state: "reserved", job: jobDoc };
      });

      if (reservation.state === "already_ready") {
        return res.status(200).json({
          ok: true,
          idempotentReplay: true,
          job: reservation.job,
        });
      }
      if (reservation.state === "in_progress") {
        return res.status(409).json({ error: "Render job is already in progress" });
      }

      const tenantDir = path.join(outputRootDir, validated.businessId);
      const destinationMp4Path = path.join(tenantDir, `${jobId}.mp4`);

      try {
        const probe = await renderTimelineToVerifiedMp4({
          jobId,
          preset: validated.preset,
          clips: validated.clips,
          destinationMp4Path,
        });

        const downloadPath = `/api/marketing/render-mp4/${encodeURIComponent(jobId)}/download?businessId=${encodeURIComponent(validated.businessId)}`;
        const completedJob = {
          jobId,
          businessId: validated.businessId,
          campaignId: validated.campaignId,
          preset: validated.presetKey,
          status: "READY",
          outputMp4Url: downloadPath,
          probe,
          completedAtUtc: new Date().toISOString(),
        };
        await jobRef.set(completedJob, { merge: true });

        return res.status(200).json({
          ok: true,
          idempotentReplay: false,
          job: completedJob,
        });
      } catch (renderErr) {
        await jobRef.set(
          {
            status: "FAILED",
            errorMessage: String(renderErr?.message || renderErr).slice(0, 500),
            failedAtUtc: new Date().toISOString(),
          },
          { merge: true }
        );
        return res.status(500).json({
          error: renderErr?.message || "MP4 rendering failed",
        });
      }
    } catch (err) {
      const code = Number(err?.statusCode) || 500;
      return res.status(code).json({ error: err?.message || "Invalid render request" });
    }
  });

  app.post("/api/marketing/studio-tool", async (req, res) => {
    try {
      const businessId = String(req.body?.businessId || "").trim();
      if (!/^[a-zA-Z0-9_-]{3,128}$/.test(businessId)) {
        return res.status(400).json({ error: "Valid businessId is required" });
      }
      const authCtx = await authorizeTenantMember(req, res, businessId);
      if (!authCtx) return;
      const month = new Date().toISOString().slice(0, 7);
      const usageRef = authCtx.tenantRef.collection("studio_usage").doc(month);
      const limit = Number(process.env.TMG_STUDIO_MONTHLY_LIMIT || 1000);
      const usageSnap = await usageRef.get().catch(() => null);
      const used = Number(usageSnap?.data()?.totalJobs || 0);
      if (used >= limit) {
        return res.status(429).json({ error: `Monthly cloud studio limit reached (${limit}). Use Windows Studio or upgrade.` });
      }
      const result = await runStudioTool(req.body || {});
      const toolKey = String(req.body?.tool || "unknown").replace(/[^a-zA-Z0-9]/g, "_");
      await usageRef.set({
        totalJobs: admin.firestore.FieldValue.increment(1),
        [`tool_${toolKey}`]: admin.firestore.FieldValue.increment(1),
        lastTool: String(req.body?.tool || ""),
        lastUid: authCtx.uid,
        updatedAtUtc: new Date().toISOString(),
      }, { merge: true }).catch(() => {});
      return res.status(200).json({ ok: true, usage: { used: used + 1, limit }, ...result });
    } catch (err) {
      return res.status(Number(err?.statusCode) || 500).json({ error: err?.message || "Studio tool failed" });
    }
  });
  app.get("/api/marketing/render-mp4/:jobId/download", async (req, res) => {
    try {
      const businessId = String(req.query.businessId || "").trim();
      const jobId = String(req.params.jobId || "").trim();
      if (!/^[a-zA-Z0-9_-]{3,128}$/.test(businessId) || !/^[a-zA-Z0-9_-]{3,128}$/.test(jobId)) {
        return res.status(400).json({ error: "Valid businessId and jobId are required" });
      }

      const authCtx = await authorizeTenantMember(req, res, businessId);
      if (!authCtx) return;

      const jobSnap = await authCtx.tenantRef.collection("marketing_render_jobs").doc(jobId).get();
      if (!jobSnap.exists || jobSnap.data()?.status !== "READY") {
        return res.status(404).json({ error: "Verified MP4 output not found" });
      }

      const filePath = path.join(outputRootDir, businessId, `${jobId}.mp4`);
      if (!fs.existsSync(filePath)) {
        return res.status(404).json({ error: "MP4 binary artifact missing on storage" });
      }

      res.setHeader("Content-Type", "video/mp4");
      res.setHeader("Content-Disposition", `attachment; filename="${jobId}.mp4"`);
      return res.status(200).send(fs.readFileSync(filePath));
    } catch (err) {
      return res.status(500).json({ error: err?.message || "Download failed" });
    }
  });
}

module.exports = { registerMarketingRenderRoutes };

