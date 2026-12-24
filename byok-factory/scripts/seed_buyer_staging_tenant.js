#!/usr/bin/env node
/**
 * TMG BYOK Staging Tenant Seeder (Sprint 5H-P0-05 Stage A)
 * Usage:
 *   $env:FIREBASE_PROJECT_ID="acme-marketing-staging"
 *   $env:FIREBASE_SERVICE_ACCOUNT_JSON='{"type":"service_account",...}'
 *   node byok-factory/scripts/seed_buyer_staging_tenant.js --businessId biz_acme_stage --businessName "Acme Retail Group" --ownerEmail owner@example.com --ownerPassword "StrongStagingPass123!"
 */
const admin = require("../../render-backend/node_modules/firebase-admin");

function parseArgs(argv) {
  const args = {
    businessId: "biz_acme_stage",
    businessName: "Acme Retail Group",
    ownerEmail: "",
    ownerPassword: "",
  };
  for (let i = 2; i < argv.length; i += 2) {
    const key = (argv[i] || "").replace(/^--/, "");
    const val = argv[i + 1] || "";
    if (key in args) args[key] = val.trim();
  }
  return args;
}

async function main() {
  const args = parseArgs(process.argv);
  if (!args.ownerEmail || !args.ownerPassword) {
    throw new Error("Both --ownerEmail and --ownerPassword are required.");
  }
  if (!/^[a-zA-Z0-9._-]{3,120}$/.test(args.businessId)) {
    throw new Error(`Invalid --businessId: ${args.businessId}`);
  }

  const projectId = String(process.env.FIREBASE_PROJECT_ID || "").trim();
  const saRaw = String(process.env.FIREBASE_SERVICE_ACCOUNT_JSON || "").trim();
  if (!projectId || !saRaw) {
    throw new Error("FIREBASE_PROJECT_ID and FIREBASE_SERVICE_ACCOUNT_JSON environment variables must be set.");
  }

  const serviceAccount = JSON.parse(saRaw);
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    projectId,
  });

  const auth = admin.auth();
  const db = admin.firestore();

  let userRecord;
  try {
    userRecord = await auth.getUserByEmail(args.ownerEmail);
    console.log(`Found existing Firebase Auth owner user: ${userRecord.uid}`);
  } catch (err) {
    if (err && err.code === "auth/user-not-found") {
      userRecord = await auth.createUser({
        email: args.ownerEmail,
        password: args.ownerPassword,
        emailVerified: true,
        displayName: `${args.businessName} Owner`,
      });
      console.log(`Created new Firebase Auth owner user: ${userRecord.uid}`);
    } else {
      throw err;
    }
  }

  const nowIso = new Date().toISOString();
  const tenantRef = db.collection("businesses").doc(args.businessId);
  const memberRef = tenantRef.collection("members").doc(userRecord.uid);

  await tenantRef.set(
    {
      businessId: args.businessId,
      ownerUid: userRecord.uid,
      bossName: args.businessName,
      name: args.businessName,
      lifecycleState: "active",
      aiConsentEnabled: true,
      updatedAtUtc: nowIso,
    },
    { merge: true }
  );

  await memberRef.set(
    {
      userId: userRecord.uid,
      businessId: args.businessId,
      businessName: args.businessName,
      email: args.ownerEmail,
      role: "BOSS",
      status: "active",
      permissions: [
        "documents.read",
        "documents.write",
        "documents.approve",
        "documents.delete",
      ],
      branchIds: ["ALL"],
      updatedAtUtc: nowIso,
    },
    { merge: true }
  );

  console.log("\n=== BUYER STAGING TENANT SEEDED SUCCESSFULLY ===");
  console.log(`Firebase Project : ${projectId}`);
  console.log(`Business ID      : ${args.businessId}`);
  console.log(`Business Name    : ${args.businessName}`);
  console.log(`Owner UID        : ${userRecord.uid}`);
  console.log(`Owner Email      : ${args.ownerEmail}`);
  console.log("Next step: Sign in via the buyer app to trigger atomic first-device bootstrap.");
}

main().catch((err) => {
  console.error("Staging seed failed:", err.message || err);
  process.exit(1);
});
