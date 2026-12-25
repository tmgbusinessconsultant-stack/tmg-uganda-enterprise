const { FieldValue } = require("firebase-admin/firestore");

class MarketingPublishJobRepository {
  constructor(db) {
    this.db = db;
  }

  jobRef(businessId, idempotencyKey) {
    return this.db
      .collection("businesses")
      .doc(businessId)
      .collection("marketing_publish_jobs")
      .doc(idempotencyKey);
  }

  publicationRef(businessId, idempotencyKey) {
    return this.db
      .collection("businesses")
      .doc(businessId)
      .collection("marketing_publications")
      .doc(idempotencyKey);
  }

  /**
   * Atomically reserves an idempotency key before invoking an external provider.
   * Returns:
   *  - { state: "already_published", receipt } if already completed for the exact same campaign/revision/hash/platform
   *  - { state: "in_progress", job } if another concurrent worker already reserved this key for the same payload
   *  - { state: "reserved", job } if this caller won the atomic reservation
   * Throws HTTP-coded errors on conflicts (409).
   */
  async reserveAtomicJob({
    businessId,
    campaignId,
    campaignRevision,
    approvedContentHash,
    platform,
    idempotencyKey,
    requestedByUid,
  }) {
    const ref = this.jobRef(businessId, idempotencyKey);
    const pubRef = this.publicationRef(businessId, idempotencyKey);
    const nowIso = new Date().toISOString();

    return this.db.runTransaction(async (tx) => {
      const existingSnap = await tx.get(ref);
      const existingPubSnap = await tx.get(pubRef);

      if (existingSnap.exists) {
        const job = existingSnap.data() || {};
        const sameTarget =
          job.campaignId === campaignId &&
          Number(job.campaignRevision) === Number(campaignRevision) &&
          job.approvedContentHash === approvedContentHash &&
          job.platform === platform;

        if (!sameTarget) {
          const conflict = new Error(
            "Idempotency key is already bound to a different campaign, revision, or platform"
          );
          conflict.statusCode = 409;
          throw conflict;
        }

        if (job.status === "PUBLISHED" && existingPubSnap.exists) {
          return {
            state: "already_published",
            receipt: existingPubSnap.data(),
          };
        }

        if (job.status === "RESERVED") {
          return {
            state: "in_progress",
            job,
          };
        }
      }

      const jobRecord = {
        businessId,
        campaignId,
        campaignRevision: Number(campaignRevision),
        approvedContentHash,
        platform,
        idempotencyKey,
        requestedByUid,
        status: "RESERVED",
        createdAtUtc: nowIso,
        updatedAt: FieldValue.serverTimestamp(),
      };
      tx.set(ref, jobRecord);
      return { state: "reserved", job: jobRecord };
    });
  }

  async markJobPublished({
    businessId,
    idempotencyKey,
    receipt,
  }) {
    const ref = this.jobRef(businessId, idempotencyKey);
    const pubRef = this.publicationRef(businessId, idempotencyKey);

    await this.db.runTransaction(async (tx) => {
      tx.set(pubRef, {
        ...receipt,
        serverVerified: true,
        persistedAt: FieldValue.serverTimestamp(),
      });
      tx.update(ref, {
        status: "PUBLISHED",
        providerPublicationId: receipt.providerPublicationId,
        publishedAtUtc: receipt.publishedAtUtc,
        updatedAt: FieldValue.serverTimestamp(),
      });
    });
  }

  async markJobFailed({
    businessId,
    idempotencyKey,
    errorMessage,
  }) {
    const ref = this.jobRef(businessId, idempotencyKey);
    await ref.set(
      {
        status: "FAILED",
        lastError: String(errorMessage || "Provider execution failed").slice(0, 500),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
}

module.exports = { MarketingPublishJobRepository };
