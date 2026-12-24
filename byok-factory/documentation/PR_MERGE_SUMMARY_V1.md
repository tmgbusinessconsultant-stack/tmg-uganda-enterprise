# Pull Request: TMG AI Marketing Studio v1, Enterprise Security Hardening & BYOK Starter Factory

## Summary
- **Branch**: `feature/ai-marketing-studio-v1` -> `main`
- **Features Delivered**:
  1. **TMG AI Marketing Studio (`lib/features/ai_marketing_studio/`)**: Grounded product-snapshot campaign generation (`15s`/`30s`/`60s`), multilingual localization (`en`, `ar`, `sw`, `lg`), 3-layer deterministic QA validation, approval invalidation on content edit, offline sync queue with revision conflict protection, tenant cache purge on sign-out, and Unicode/Arabic PDF production brief export.
  2. **Standalone BYOK White-Label App (`lib/byok_main.dart` & `MarketingWorkspace`)**: Decoupled workspace contract (`23` Dart files), verified Firebase custom actor-session login (`BuyerAuthenticatedWorkspaceGate`), fail-closed AI governance policy evaluation, and strict buyer backend isolation (`BuyerBackendConfig.enforceBuyerIsolation`).
  3. **Trusted Actor Session & Firestore Security Hardening (`render-backend/server.js` & `firestore.rules`)**: Server-minted custom actor tokens (`POST /api/auth/establish-actor-session`), atomic first-device bootstrap via Firestore transactions, explicit `ownerUid` check, exact trusted-device branch binding, real-time device revocation checks in `/api/ai-proxy`, and explicit Firestore campaign revision/state-transition/approval-metadata rules.
  4. **BYOK Commercial Release Factory (`byok-factory/`)**: Clean-source exporter (`export_byok_kit.ps1`), CycloneDX 1.5 SBOM generator, cross-platform Web/Android/Windows buyer branding (`apply_buyer_identity.ps1`), 1:1 SHA-256 bijection validator (`validate_byok_kit.ps1`), one-command commercial ZIP bundler (`build_release_zip.ps1`), and staging tenant seeder (`seed_buyer_staging_tenant.js`).

## Verified Automated & Emulator Test Evidence
- [x] **Flutter Static Analysis**: `flutter analyze --no-pub` -> `0` issues.
- [x] **Full Flutter Repository Regression**: `flutter test -j 1` -> `661` passed (`30/30` Marketing Studio & buyer isolation tests).
- [x] **Node Backend Security Suite**: `npm test` (`render-backend`) -> `27/27` tests passing.
- [x] **Live Firestore Emulator Authorization & Concurrency Suite**: `firebase emulators:exec` -> `5/5` tests passing.
- [x] **BYOK Factory & Tamper Detection Suite**: `test_byok_factory.ps1` -> `6/6` checks passing.
- [x] **Clean-Room ZIP Extraction & Independent Build**: `test_zip_extraction_build.ps1` -> `178/178` file checksums verified, `23/23` Dart imports resolved, `flutter build web -t lib/byok_main.dart` succeeded.

## Pre-Merge & Commercial Release Checklist
- [ ] Complete isolated buyer staging deployment (`C:\Staging\buyer_rc1`) using `seed_buyer_staging_tenant.js` and `render.buyer.yaml`.
- [ ] Verify end-to-end staging workflow: first-device `BOSS` bootstrap -> campaign generation -> edit & approval invalidation -> `BOSS` approval -> PDF export -> device revocation check.
- [ ] Merge `feature/ai-marketing-studio-v1` into `main` via Pull Request.
- [ ] Tag `v5.7.0` on `main` and generate the final commercial distribution archive from the tagged commit.
