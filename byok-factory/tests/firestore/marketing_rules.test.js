const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const PROJECT_ID = 'demo-tmg-marketing-security';
const RULES_PATH = path.resolve(__dirname, '../../../firestore.rules');

let testEnv;

function tenantContext(uid, businessId, role, deviceId = `dev_${uid}`, branchId = 'branch_main') {
  return testEnv.authenticatedContext(uid, {
    actorSession: true,
    businessId,
    branchId,
    role,
    deviceId,
    firebase: { sign_in_provider: 'custom' },
  });
}

async function seedTenantFixtures() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();

    // Tenant A Members & Trusted Devices
    const membersA = [
      { uid: 'owner_a', role: 'BOSS', status: 'active', perms: ['documents.read', 'documents.write', 'documents.approve', 'documents.delete'] },
      { uid: 'editor_a', role: 'STAFF', status: 'active', perms: ['documents.read', 'documents.write'] },
      { uid: 'cashier_a', role: 'WORKER', status: 'active', perms: ['documents.read'] },
      { uid: 'inactive_a', role: 'BOSS', status: 'suspended', perms: ['documents.read', 'documents.write', 'documents.approve'] },
    ];
    for (const m of membersA) {
      await db.doc(`businesses/biz_a/members/${m.uid}`).set({
        userId: m.uid,
        businessId: 'biz_a',
        role: m.role,
        status: m.status,
        permissions: m.perms,
        branchIds: ['ALL'],
      });
      await db.doc(`businesses/biz_a/trusted_devices/dev_${m.uid}`).set({
        userId: m.uid,
        businessId: 'biz_a',
        branchId: 'branch_main',
        actorRole: m.role,
        revoked: false,
      });
    }

    // Tenant B Owner
    await db.doc('businesses/biz_b/members/owner_b').set({
      userId: 'owner_b',
      businessId: 'biz_b',
      role: 'BOSS',
      status: 'active',
      permissions: ['documents.read', 'documents.write', 'documents.approve', 'documents.delete'],
      branchIds: ['ALL'],
    });
    await db.doc('businesses/biz_b/trusted_devices/dev_owner_b').set({
      userId: 'owner_b',
      businessId: 'biz_b',
      branchId: 'branch_main',
      actorRole: 'BOSS',
      revoked: false,
    });

    // Seed Tenant B campaign & brand
    await db.doc('businesses/biz_b/marketing_campaigns/cmp_b1').set({
      campaignId: 'cmp_b1',
      businessId: 'biz_b',
      revision: 1,
      status: 'draft',
      title: 'Tenant B Private Campaign',
      createdAtUtc: '2026-12-24T00:00:00Z',
      updatedAtUtc: '2026-12-24T00:00:00Z',
    });
    await db.doc('businesses/biz_a/marketing_brands/default').set({
      businessId: 'biz_a',
      businessName: 'Tenant A Retail',
    });
  });
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(RULES_PATH, 'utf8'),
    },
  });
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedTenantFixtures();
});

test('1. Unauthenticated and inactive members are denied reading or creating campaigns', async () => {
  const unauthDb = testEnv.unauthenticatedContext().firestore();
  await assertFails(unauthDb.doc('businesses/biz_b/marketing_campaigns/cmp_b1').get());

  const inactiveDb = tenantContext('inactive_a', 'biz_a', 'BOSS').firestore();
  await assertFails(
    inactiveDb.doc('businesses/biz_a/marketing_campaigns/cmp_inactive').set({
      campaignId: 'cmp_inactive',
      businessId: 'biz_a',
      revision: 1,
      status: 'draft',
      createdAtUtc: '2026-12-24T00:00:00Z',
      updatedAtUtc: '2026-12-24T00:00:00Z',
    })
  );
});

test('2. Cross-tenant isolation blocks Tenant A owner from reading or modifying Tenant B campaigns', async () => {
  const ownerADb = tenantContext('owner_a', 'biz_a', 'BOSS').firestore();
  await assertFails(ownerADb.doc('businesses/biz_b/marketing_campaigns/cmp_b1').get());
  await assertFails(
    ownerADb.doc('businesses/biz_b/marketing_campaigns/cmp_b1').update({
      title: 'Hacked by Tenant A',
    })
  );
});

test('3. Editor creates & updates draft; Cashier is denied approval; Owner approves with valid UID & timestamp', async () => {
  const editorDb = tenantContext('editor_a', 'biz_a', 'STAFF').firestore();
  const cashierDb = tenantContext('cashier_a', 'biz_a', 'WORKER').firestore();
  const ownerDb = tenantContext('owner_a', 'biz_a', 'BOSS').firestore();

  const refA = 'businesses/biz_a/marketing_campaigns/cmp_a1';

  // Editor creates draft
  await assertSucceeds(
    editorDb.doc(refA).set({
      campaignId: 'cmp_a1',
      businessId: 'biz_a',
      revision: 1,
      status: 'draft',
      title: 'Fresh Coffee Promo',
      createdAtUtc: '2026-12-24T01:00:00Z',
      updatedAtUtc: '2026-12-24T01:00:00Z',
    })
  );

  // Editor updates draft to revision 2
  await assertSucceeds(
    editorDb.doc(refA).update({
      revision: 2,
      status: 'needsReview',
      title: 'Fresh Coffee Promo v2',
      updatedAtUtc: '2026-12-24T01:05:00Z',
    })
  );

  // Cashier denied approval
  await assertFails(
    cashierDb.doc(refA).update({
      status: 'approved',
      approvedByUid: 'cashier_a',
      approvedAtUtc: '2026-12-24T01:06:00Z',
    })
  );

  // Forged reviewer UID denied even for Owner
  await assertFails(
    ownerDb.doc(refA).update({
      status: 'approved',
      approvedByUid: 'forged_uid',
      approvedAtUtc: '2026-12-24T01:06:00Z',
    })
  );

  // Authorized Owner approves with matching UID & ISO timestamp
  await assertSucceeds(
    ownerDb.doc(refA).update({
      status: 'approved',
      approvedByUid: 'owner_a',
      approvedAtUtc: '2026-12-24T01:07:00Z',
      updatedAtUtc: '2026-12-24T01:07:00Z',
    })
  );

  // Revision rollback denied
  await assertFails(
    ownerDb.doc(refA).update({
      revision: 1,
    })
  );

  // Modifying approved campaign without invalidating approval denied
  await assertFails(
    editorDb.doc(refA).update({
      title: 'Silent Tamper While Approved',
    })
  );

  // Editing approved campaign WITH invalidation to needsReview & clearing approval metadata succeeds
  await assertSucceeds(
    editorDb.doc(refA).set({
      campaignId: 'cmp_a1',
      businessId: 'biz_a',
      revision: 3,
      status: 'needsReview',
      title: 'Edited Copy Requiring Reapproval',
      createdAtUtc: '2026-12-24T01:00:00Z',
      updatedAtUtc: '2026-12-24T01:10:00Z',
    })
  );
});

test('4. Brand profile ownership tampering is denied', async () => {
  const ownerDb = tenantContext('owner_a', 'biz_a', 'BOSS').firestore();
  await assertFails(
    ownerDb.doc('businesses/biz_a/marketing_brands/default').update({
      businessId: 'biz_b',
    })
  );
});
