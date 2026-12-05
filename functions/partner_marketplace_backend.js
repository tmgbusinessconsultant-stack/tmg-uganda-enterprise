/**
 * TMG Partner Marketplace — Firebase Cloud Functions Backend Blueprint
 * 1. issuePartnerCustomToken: Mints Zero-Trust Firebase Auth custom tokens with { role: 'PARTNER', partnerId }
 * 2. handlePaymentGatewayWebhook: Verifies provider webhooks (MTN MoMo / Flutterwave / QPay / Stripe)
 */
const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('crypto');
if (!admin.apps.length) {
  admin.initializeApp();
}
exports.issuePartnerCustomToken = functions.https.onCall(async (data) => {
  const phoneOrId = String(data.phoneOrId || '').trim();
  const pinHash = String(data.pinHash || '').trim();
  if (!phoneOrId || !pinHash) {
    throw new functions.https.HttpsError('invalid-argument', 'Phone/ID and PIN hash are required.');
  }
  const db = admin.firestore();
  let snap = await db.collection('marketplace_partners').doc(phoneOrId).get();
  if (!snap.exists) {
    const q = await db.collection('marketplace_partners').where('phone', '==', phoneOrId).limit(1).get();
    if (!q.empty) snap = q.docs[0];
  }
  if (!snap.exists) {
    throw new functions.https.HttpsError('not-found', 'Partner account not found.');
  }
  const partner = snap.data();
  if (partner.isBlacklisted === true || partner.verificationStatus !== 'verified') {
    throw new functions.https.HttpsError('permission-denied', 'Partner is not verified or is blacklisted.');
  }
  if (partner.accessPin !== pinHash) {
    throw new functions.https.HttpsError('unauthenticated', 'Invalid Partner PIN.');
  }
  const token = await admin.auth().createCustomToken(partner.partnerId, {
    role: 'PARTNER',
    partnerId: partner.partnerId,
    actorSession: true,
  });
  return { token, partnerId: partner.partnerId };
});
exports.handlePaymentGatewayWebhook = functions.https.onRequest(async (req, res) => {
  const secret = process.env.TMG_WEBHOOK_SECRET || '';
  const signature = req.headers['x-tmg-signature'] || '';
  if (secret) {
    const expected = crypto.createHmac('sha256', secret).update(JSON.stringify(req.body)).digest('hex');
    if (signature !== expected) {
      res.status(401).json({ error: 'Invalid webhook signature' });
      return;
    }
  }
  const { requestId, status, providerReference } = req.body || {};
  if (!requestId) {
    res.status(400).json({ error: 'requestId required' });
    return;
  }
  const db = admin.firestore();
  const wRef = db.collection('marketplace_partner_withdrawals').doc(String(requestId));
  await db.runTransaction(async (tx) => {
    const doc = await tx.get(wRef);
    if (!doc.exists) return;
    const current = doc.data();
    if (current.status === 'paid') return; // Idempotent guard
    if (status === 'SUCCESS') {
      tx.update(wRef, {
        status: 'paid',
        referenceCode: String(providerReference || `GW-${requestId}`),
        paidAt: new Date().toISOString(),
      });
    }
  });
  res.status(200).json({ ok: true });
});