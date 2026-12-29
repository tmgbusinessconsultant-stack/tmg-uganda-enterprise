// POST /api/marketplace/rfqs/:rfqId/accept-order
// Buyer accepts quote -> idempotent marketplace_orders/{rfqId} +
// atomic stock reservation. Replaces Cloud Function (no Blaze needed).
const { planReservation, orderTotal } = require("./order_engine");

function registerMarketplaceOrderRoutes({ app, authClient, firestoreDb, FieldValue }) {
  app.post("/api/marketplace/rfqs/:rfqId/accept-order", async (req, res) => {
    try {
      const authHeader = String(req.headers.authorization || "");
      if (!authHeader.startsWith("Bearer ")) {
        return res.status(401).json({ error: "Missing Bearer token" });
      }
      const decoded = await authClient.verifyIdToken(authHeader.slice(7).trim(), true);
      const uid = String(decoded.uid || "");
      const rfqId = String(req.params.rfqId || "").trim();
      if (!uid || !rfqId || rfqId.includes("/")) {
        return res.status(400).json({ error: "Valid rfqId required" });
      }
      const rfqRef = firestoreDb.collection("marketplace_rfqs").doc(rfqId);
      const rfqSnap = await rfqRef.get();
      if (!rfqSnap.exists) return res.status(404).json({ error: "RFQ not found" });
      const rfq = rfqSnap.data() || {};
      let isBuyer = String(rfq.buyerUid || "") === uid;
      const buyerBusinessId = String(rfq.buyerBusinessId || "");
      if (!isBuyer && buyerBusinessId) {
        const m = await firestoreDb.collection("businesses").doc(buyerBusinessId)
          .collection("members").doc(uid).get();
        isBuyer = m.exists && String((m.data() || {}).status || "").toLowerCase() === "active";
      }
      if (!isBuyer) return res.status(403).json({ error: "Only the buyer can accept this quotation" });
      if (!["QUOTED", "ACCEPTED"].includes(String(rfq.status || ""))) {
        return res.status(409).json({ error: `RFQ is ${rfq.status}, not QUOTED` });
      }
      const sellerBusinessId = String(rfq.sellerBusinessId || "");
      const items = Array.isArray(rfq.items) ? rfq.items : [];
      const orderRef = firestoreDb.collection("marketplace_orders").doc(rfqId);
      const outcome = await firestoreDb.runTransaction(async (tx) => {
        const existing = await tx.get(orderRef);
        if (existing.exists) {
          const o = existing.data() || {};
          return { orderId: rfqId, status: o.status, duplicate: true };
        }
        const catalogById = {}; const itemRefs = {};
        for (const raw of items) {
          const pid = String(raw.productId || "");
          if (!pid || itemRefs[pid]) continue;
          itemRefs[pid] = firestoreDb.collection("businesses").doc(sellerBusinessId)
            .collection("catalog_items").doc(pid);
          const snap = await tx.get(itemRefs[pid]);
          if (snap.exists) catalogById[pid] = snap.data() || {};
        }
        const plan = planReservation(items, catalogById);
        const now = new Date().toISOString();
        const status = plan.hold ? "STOCK_HOLD" : "RESERVED";
        tx.create(orderRef, {
          orderId: rfqId, rfqId, sellerBusinessId, buyerBusinessId,
          buyerUid: String(rfq.buyerUid || ""), buyerName: String(rfq.buyerName || ""),
          buyerPhone: String(rfq.buyerPhone || ""), buyerEmail: String(rfq.buyerEmail || ""),
          currency: String(rfq.currency || "UGX"), items,
          totalAmount: Number(rfq.quotedTotalAmount || 0) > 0
            ? Number(rfq.quotedTotalAmount) : orderTotal(items),
          status, paymentStatus: "UNPAID", fulfillmentStatus: "PENDING",
          reservation: plan.lines, createdAtUtc: now, updatedAtUtc: now,
        });
        if (!plan.hold) {
          for (const line of plan.lines) {
            if (line.state === "RESERVE") {
              tx.update(itemRefs[line.productId], { reservedQty: FieldValue.increment(line.qty) });
            }
          }
        }
        tx.update(rfqRef, { status: "ACCEPTED", orderId: rfqId, orderStatus: status, updatedAtUtc: now });
        return { orderId: rfqId, status, duplicate: false };
      });
      return res.status(200).json({ ok: true, ...outcome });
    } catch (err) {
      console.error("accept-order failed:", err);
      return res.status(500).json({ error: "Could not create order" });
    }
  });
}
module.exports = { registerMarketplaceOrderRoutes };
