# TMG AI Marketing Studio & BYOK Starter Factory — Release Acceptance & Rollback Runbook

## 1. Pre-Merge & Staging Acceptance Checklist
- [x] `flutter analyze --no-pub` passes with 0 errors and 0 warnings across the repository.
- [x] All 9 Marketing Studio & Buyer Isolation test suites pass (`30/30` tests).
- [x] `render-backend` security & AI gateway test suite passes (`24/24` tests).
- [x] `byok-factory/tests/test_byok_factory.ps1` passes (`5/5` tests: separated client/server config, CycloneDX 1.5 SBOM, buyer branding, non-empty overwrite refusal, strict SHA-256 bijection & leak detection).
- [x] `byok-factory/tests/test_clean_room_build.ps1` passes (`23` Dart files 100% resolved, clean-room `flutter analyze`, independent `flutter build web -t lib/byok_main.dart`).
- [x] **Firestore Emulator & Rules Verification**: Verified live via irebase emulators:exec --project demo-tmg-marketing-security --only firestore "npm test" (4/4 suites passing). Run `firebase emulators:exec --only firestore "npm test"` against `firestore.rules` before deploying rules to production.
- [ ] **Buyer Staging Smoke Test**: Provision a dedicated buyer Firebase project + Render service from `templates/render.buyer.yaml`, sign in with an active `BOSS` account, generate a 30s campaign, approve it, export a PDF, and verify `SHA256SUMS.txt`.

## 2. Rollback Procedure
1. **Firestore Rules Rollback**: Revert `firestore.rules` to the previous release commit (`git checkout <prev_commit> -- firestore.rules`) and run `firebase deploy --only firestore:rules`.
2. **Backend Rollback**: Trigger Render instant rollback to the prior healthy deploy commit in the Render dashboard.
3. **Client Rollback**: Re-deploy the prior tagged release bundle (`v5.6.9`) and disable the Marketing Studio entry chip via remote feature flag if needed.
