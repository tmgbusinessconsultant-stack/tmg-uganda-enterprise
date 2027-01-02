"use strict";

const APPROVED_COUNTRY_CURRENCIES = {
  QA: new Set(["QAR"]),
  AE: new Set(["AED"]),
  SA: new Set(["SAR"]),
  KW: new Set(["KWD"]),
  OM: new Set(["OMR"]),
  UG: new Set(["UGX", "USD"]),
  KE: new Set(["KES", "USD"]),
  GB: new Set(["GBP"]),
  US: new Set(["USD"]),
};

const VALID_MOVEMENT_TYPES = new Set([
  "pendingCollection",
  "settlementRelease",
  "reservePayout",
  "completePayout",
  "releaseReserve",
  "disputeHold",
  "disputeResolved",
  "platformFee",
  "cashCollected",
  "reconciliationException",
]);

function computeBalanceFromMovements(movements, currencyCode) {
  let pendingMinor = 0;
  let availableMinor = 0;
  let reservedMinor = 0;
  let disputedMinor = 0;
  let platformPayableMinor = 0;
  let cashCollectedMinor = 0;
  let reconciliationExceptionMinor = 0;

  for (const m of movements) {
    const amt = Number(m.amountMinor || 0);
    switch (m.type) {
      case "pendingCollection":
        pendingMinor += amt;
        break;
      case "settlementRelease":
        pendingMinor = Math.max(0, pendingMinor - amt);
        availableMinor += amt;
        break;
      case "reservePayout":
        availableMinor -= amt;
        reservedMinor += amt;
        break;
      case "completePayout":
        reservedMinor -= amt;
        break;
      case "releaseReserve":
        reservedMinor -= amt;
        availableMinor += amt;
        break;
      case "disputeHold":
        availableMinor -= amt;
        disputedMinor += amt;
        break;
      case "disputeResolved":
        disputedMinor = Math.max(0, disputedMinor - amt);
        availableMinor += amt;
        break;
      case "platformFee":
        availableMinor -= amt;
        platformPayableMinor += amt;
        break;
      case "cashCollected":
        cashCollectedMinor += amt;
        break;
      case "reconciliationException":
        reconciliationExceptionMinor += amt;
        break;
    }
  }

  return {
    currencyCode,
    pendingMinor,
    availableMinor,
    reservedMinor,
    withdrawableMinor: Math.max(0, availableMinor),
    disputedMinor,
    platformPayableMinor,
    cashCollectedMinor,
    reconciliationExceptionMinor,
  };
}

function registerEnterpriseAccountRoutes({ app, authClient, firestoreDb }) {
  async function authenticateActor(req, expectedBusinessId) {
    const authHeader = String(req.headers.authorization || "");
    const idToken = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!idToken) {
      return { error: "Missing Bearer token", status: 401 };
    }
    let decoded;
    try {
      decoded = await authClient.verifyIdToken(idToken, true);
    } catch (_) {
      return { error: "Invalid or revoked Firebase token", status: 401 };
    }
    const uid = String(decoded.uid || "").trim();
    const cleanBiz = String(expectedBusinessId || "").trim();
    if (!uid || !cleanBiz) {
      return { error: "Missing uid or businessId", status: 400 };
    }

    const memberSnap = await firestoreDb
      .collection("businesses")
      .doc(cleanBiz)
      .collection("members")
      .doc(uid)
      .get();
    if (!memberSnap.exists) {
      return { error: "Actor is not an active member of this tenant", status: 403 };
    }
    const member = memberSnap.data() || {};
    if (String(member.status || "active").toLowerCase() !== "active") {
      return { error: "Tenant membership is suspended", status: 403 };
    }
    return {
      uid,
      businessId: cleanBiz,
      role: String(member.role || "WORKER").toUpperCase(),
    };
  }

  app.post("/api/accounts/open", async (req, res) => {
    try {
      const body = req.body || {};
      const businessId = String(body.businessId || "").trim();
      const accountId = String(body.accountId || "").trim();
      const legalOwnerName = String(body.legalOwnerName || "").trim();
      const countryCode = String(body.countryCode || "").trim().toUpperCase();
      const currencyCode = String(body.currencyCode || "").trim().toUpperCase();
      const verifiedPayoutDestination = String(body.verifiedPayoutDestination || "").trim();

      const auth = await authenticateActor(req, businessId);
      if (auth.error) return res.status(auth.status).json({ error: auth.error });

      if (!["BOSS", "OWNER", "ADMIN"].includes(auth.role)) {
        return res.status(403).json({ error: "Only BOSS, OWNER, or ADMIN may open an Enterprise Account" });
      }
      if (!accountId || !legalOwnerName || !verifiedPayoutDestination) {
        return res.status(400).json({ error: "accountId, legalOwnerName, and verifiedPayoutDestination are required" });
      }
      const allowedCurrencies = APPROVED_COUNTRY_CURRENCIES[countryCode];
      if (!allowedCurrencies || !allowedCurrencies.has(currencyCode)) {
        return res.status(403).json({
          error: `Country/currency (${countryCode}/${currencyCode}) is not approved for live Enterprise Account operations`,
        });
      }

      const accRef = firestoreDb
        .collection("businesses")
        .doc(businessId)
        .collection("enterprise_accounts")
        .doc(accountId);

      const existing = await accRef.get();
      if (existing.exists) {
        return res.status(200).json({ ok: true, idempotent: true, account: existing.data() });
      }

      const account = {
        accountId,
        businessId,
        legalOwnerId: auth.uid,
        legalOwnerName,
        countryCode,
        currencyCode,
        verifiedPayoutDestination,
        status: "active",
        createdAtUtc: new Date().toISOString(),
      };
      await accRef.set(account);
      return res.status(201).json({ ok: true, account });
    } catch (err) {
      return res.status(500).json({ error: String(err && err.message ? err.message : err) });
    }
  });

  app.get("/api/accounts/:businessId/:accountId/balance", async (req, res) => {
    try {
      const businessId = String(req.params.businessId || "").trim();
      const accountId = String(req.params.accountId || "").trim();

      const auth = await authenticateActor(req, businessId);
      if (auth.error) return res.status(auth.status).json({ error: auth.error });

      const accRef = firestoreDb
        .collection("businesses")
        .doc(businessId)
        .collection("enterprise_accounts")
        .doc(accountId);
      const accSnap = await accRef.get();
      if (!accSnap.exists) {
        return res.status(404).json({ error: "Enterprise Account not found for tenant" });
      }
      const account = accSnap.data() || {};
      const movSnap = await accRef.collection("ledger_movements").get();
      const movements = movSnap.docs.map((d) => d.data() || {});
      const balance = computeBalanceFromMovements(movements, account.currencyCode || "USD");

      return res.status(200).json({
        ok: true,
        accountId,
        businessId,
        movementCount: movements.length,
        balance,
      });
    } catch (err) {
      return res.status(500).json({ error: String(err && err.message ? err.message : err) });
    }
  });

  app.post("/api/accounts/movements", async (req, res) => {
    try {
      const body = req.body || {};
      const businessId = String(body.businessId || "").trim();
      const accountId = String(body.accountId || "").trim();
      const idempotencyKey = String(body.idempotencyKey || "").trim();
      const type = String(body.type || "").trim();
      const amountMinor = Math.trunc(Number(body.amountMinor || 0));
      const referenceId = String(body.referenceId || "").trim();
      const makerUid = String(body.makerUid || "").trim();

      const auth = await authenticateActor(req, businessId);
      if (auth.error) return res.status(auth.status).json({ error: auth.error });

      if (!accountId || !idempotencyKey || !referenceId) {
        return res.status(400).json({ error: "accountId, idempotencyKey, and referenceId are required" });
      }
      if (!VALID_MOVEMENT_TYPES.has(type)) {
        return res.status(400).json({ error: `Invalid movement type: ${type}` });
      }
      if (!Number.isFinite(amountMinor) || amountMinor <= 0) {
        return res.status(400).json({ error: "amountMinor must be a positive integer" });
      }

      if (type === "reservePayout" || type === "completePayout") {
        if (!["BOSS", "OWNER", "ADMIN", "MANAGER"].includes(auth.role)) {
          return res.status(403).json({ error: "Insufficient role for payout authorization" });
        }
        if (!makerUid || makerUid === auth.uid) {
          return res.status(403).json({ error: "Maker-checker violation: approver cannot self-approve payout" });
        }
      }

      const accRef = firestoreDb
        .collection("businesses")
        .doc(businessId)
        .collection("enterprise_accounts")
        .doc(accountId);
      const idemRef = accRef.collection("idempotency_keys").doc(idempotencyKey);

      const txResult = await firestoreDb.runTransaction(async (tx) => {
        const accSnap = await tx.get(accRef);
        if (!accSnap.exists) {
          throw Object.assign(new Error("Enterprise Account not found for tenant"), { statusCode: 404 });
        }
        const idemSnap = await tx.get(idemRef);
        if (idemSnap.exists) {
          return { duplicate: true, movement: idemSnap.data() };
        }

        const movSnap = await tx.get(accRef.collection("ledger_movements"));
        const existingMovements = movSnap.docs.map((d) => d.data() || {});
        const account = accSnap.data() || {};
        const currentBal = computeBalanceFromMovements(existingMovements, account.currencyCode || "USD");

        if ((type === "reservePayout" || type === "disputeHold" || type === "platformFee") &&
            currentBal.availableMinor < amountMinor) {
          throw Object.assign(new Error("Insufficient available balance in Enterprise Account"), { statusCode: 409 });
        }
        if ((type === "completePayout" || type === "releaseReserve") &&
            currentBal.reservedMinor < amountMinor) {
          throw Object.assign(new Error("Insufficient reserved balance for payout completion"), { statusCode: 409 });
        }

        const movementId = `MOV-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
        const movement = {
          movementId,
          idempotencyKey,
          businessId,
          accountId,
          type,
          amountMinor,
          referenceId,
          actorUid: auth.uid,
          makerUid: makerUid || auth.uid,
          recordedAtUtc: new Date().toISOString(),
        };

        const movRef = accRef.collection("ledger_movements").doc(movementId);
        tx.set(movRef, movement);
        tx.set(idemRef, movement);

        const nextBalance = computeBalanceFromMovements(
          [...existingMovements, movement],
          account.currencyCode || "USD"
        );
        return { duplicate: false, movement, balance: nextBalance };
      });

      return res.status(txResult.duplicate ? 200 : 201).json({
        ok: true,
        ...txResult,
      });
    } catch (err) {
      const status = err && err.statusCode ? err.statusCode : 500;
      return res.status(status).json({ error: String(err && err.message ? err.message : err) });
    }
  });
}

module.exports = {
  registerEnterpriseAccountRoutes,
  computeBalanceFromMovements,
};
