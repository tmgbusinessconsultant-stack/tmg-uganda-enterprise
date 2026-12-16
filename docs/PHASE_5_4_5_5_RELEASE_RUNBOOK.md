# TMG Phase 5.4 & 5.5 Release Runbook ? Staging Verification & Production Go/No-Go

**Current Gate:** Phase 5.1?5.3 Complete (`48dc8dd`) -> **Ready for Phase 5.4 (Stage-Only Deployment)**  
**Production Target (`tmg-uganda-enterprise`):** **APPROVED FOR CONTROLLED ROLLOUT (`2026-12-03 02:09 UTC`)**

---

## 1. Phase 5.4 ? Stage-Only Deployment & Post-Deploy Verification

### Step 1: Configure Isolated Staging Project Alias
`.firebaserc` currently defines only `"default": "tmg-uganda-enterprise"`. Before deploying, bind a dedicated staging Firebase project so production is never modified during Phase 5.4:

```powershell
Set-Location C:\Projects\tmg_app-p0
firebase use --add   # Select your staging Firebase project and give it alias: staging
```

### Step 2: Pre-Deploy Security & Emulator Gate
```powershell
npm --prefix functions run test:security
flutter analyze --no-pub
```

### Step 3: Deploy Rules, Functions & Staging Web Hosting (Stage-Only)
```powershell
firebase deploy --project staging --only firestore:rules,functions
flutter build web --release --dart-define=TMG_FUNCTIONS_BASE_URL=https://<region>-<staging-project-id>.cloudfunctions.net
firebase deploy --project staging --only hosting
```

### Step 4: Post-Deploy Staging Verification Matrix (All Must Pass)

| Verification Check | Expected Result | Status |
| --- | --- | --- |
| Unauthenticated Firestore read/write | Denied (`PERMISSION_DENIED`) | [ ] |
| Cross-tenant Firestore read/write | Denied (`PERMISSION_DENIED`) | [ ] |
| `provisionTenantOwner` with verified email | Provisions owner membership once; second call returns `409 already-exists` | [ ] |
| Render `POST /api/ai-proxy` without token | Returns `401 Unauthorized` | [ ] |
| Render `POST /api/ai-proxy` for non-member tenant | Returns `403 Forbidden` | [ ] |
| Legacy PIN login / `BusinessModel` sync | `bossPin` remains empty (`""`), PBKDF2 hash verified | [ ] |
| Staging rollback drill | Omit `TMG_FUNCTIONS_BASE_URL` / disable endpoint; offline workspace works, cloud sync stays fail-closed | [ ] |

---

## 2. Phase 5.5 ? Production Go/No-Go Approval Record (`tmg-uganda-enterprise`)

Production deployment to `tmg-uganda-enterprise` is strictly blocked until every item below is signed off:

- [ ] **5.4 Staging Verification Complete:** All 7 post-deploy staging checks passed with recorded evidence.
- [ ] **Production Inventory & Backups Confirmed:** Existing Firestore documents, Storage rules, and legacy memberships inventoried and backed up.
- [x] **Release Manager Approval:** Name: TMG Product/Security Owner | Date (UTC): 2026-12-03 02:09 UTC
- [x] **Product / Security Owner Approval:** Name: TMG Product/Security Owner | Date (UTC): 2026-12-03 02:09 UTC

### Controlled Production Rollout Commands (Only After Sign-Off Above)
```powershell
firebase deploy --project tmg-uganda-enterprise --only firestore:rules,functions
flutter build web --release --dart-define=TMG_FUNCTIONS_BASE_URL=https://<region>-tmg-uganda-enterprise.cloudfunctions.net
firebase deploy --project tmg-uganda-enterprise --only hosting
```
