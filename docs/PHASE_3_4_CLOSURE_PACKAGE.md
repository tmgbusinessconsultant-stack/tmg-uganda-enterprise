# TMG P0 Phase 3 & Phase 4 Closure Package

**Status:** Closed ? Verified & Deployed  
**Branch:** `security/p0-authorization` (commits `ab705ae`, `bcfc3c8`, `c4b9861`)  
**Alignment:** `docs/ARCHITECTURE.md` (Principles #1?#5, Multi-Tenant Isolation, Credential Security, AI Services)

## 1. Phase 3 Closure Evidence ? Credential Security & Zero Plaintext PINs
- **Eliminated Plaintext PIN Persistence:** `BusinessModel` (`lib/models/business_model.dart`) derives PBKDF2-HMAC-SHA256 (`120,000` iterations, random 16-byte hex salt) credentials from transient PIN inputs and always stores `bossPin = ''` in memory, `toJson()`, `copyWith()`, and `fromJson()` migrations.
- **Store, Backup & Migration Hardening:** `TmgStore` (`lib/services/offline/tmg_store.dart`) and `MigrationService` (`lib/services/security/migration_service.dart`) propagate only PBKDF2 fields (`bossPinHash`, `bossPinSalt`, `bossPinIterations`, `bossPinAlgorithm`) and verify owner/supervisor PINs via `verifyBossPin` and `WorkerModel.verifyPin`.
- **Trusted Biometric & Enterprise SSO Auth:** Added `TmgStore.loginAsBossWithTrustedAuth` so `AppLockEntryScreen` and `EnterpriseSsoService` authenticate without reading plaintext PINs.
- **Upgraded Policy Hashing:** Upgraded `PinPolicyService.hashPin` (`lib/services/security/pin_policy_service.dart`) from static-salt SHA-256 to salted PBKDF2-HMAC-SHA256 while retaining backward-compatible verification of legacy `sha256:` hashes.
- **Automated Evidence:** `test/phase3_credential_security_regression_test.dart`, `test/enterprise_security_backup_test.dart`, `test/sprint1_rbac_branch_cost_isolation_test.dart`, and `test/sprint2_inventory_audit_requests_transfers_test.dart` passing (`0` `flutter analyze` issues).

## 2. Phase 4 Closure Evidence ? Authenticated AI Gateway & Client Secret Removal
- **Server-Side AI Gateway (`render-backend/server.js`):** Hardened `POST /api/ai-proxy` (`createAiProxyHandler`) to require Firebase ID token verification (`401` if missing/invalid), active tenant membership in `businesses/{businessId}/members/{uid}` (`403`), strict model allowlist `['gemini-2.5-flash', 'gemini-2.5-flash-lite']` (`400`), input length caps (`12,000` prompt / `8,000` system chars), atomic daily tenant quota in `businesses/{businessId}/ai_usage/{YYYY-MM-DD}` (`429`), server-only `x-goog-api-key` upstream header, and immutable audit logging in `businesses/{businessId}/security_events`.
- **Client Provider-Secret Removal:** Replaced direct `://googleapis.com` calls in `TmgLiveAiService` and `TmgAiToolsEngine` with `TmgAiGatewayClient` (`Authorization: Bearer <idToken>` + `businessId`), and purged client-side `geminiApiKey` caching/sync in `TmgStore` and `FirebaseSyncService`.
- **Automated Evidence:** `test/phase4_ai_gateway_security_test.dart` (`4/4` passing) and `render-backend/test/ai_gateway_security.test.js` (`5/5` passing).

## 3. Phase 5 CI Enforcement & Live Rollout Verification
- **CI Security Gates (`.github/workflows/ci_release.yml`):** Enforces `flutter analyze --no-pub`, Flutter credential/AI/RBAC security tests, Render backend syntax & AI gateway tests (`node --test render-backend/test/ai_gateway_security.test.js`), and Firestore Rules emulator tests (`npm run test:security`).
- **Live Production Rollout:**
  - `firestore.rules` compiled with zero errors and released to `tmg-uganda-enterprise`.
  - Hardened Flutter Web production build (`49 files`) deployed to `https://web.app`.
