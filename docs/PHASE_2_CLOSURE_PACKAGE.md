# Phase 2 Exit Gate Report — Document Isolation & Shared Templates

**Status:** **CLOSED** (Document Isolation & Shared Template Baseline Frozen) — Production Rollout remains **No-Go** pending Phases 3–5  
**Date:** 2026-12-02  
**Implementation branch:** `security/p0-authorization` in `C:\Projects\tmg_app-p0` (building on frozen Phase 1 baseline `aa53be4`)  
**Scope:** Tenant-scoped document ownership, 3-tier template & library separation, elimination of `biz_001` fallback access, AI knowledge retrieval boundaries, Firestore security rules, and existing-document migration strategy.  
**Phase 3:** **Authorized to Begin** (Credential Security Cleanup & PIN Migration). Production migration remains unauthorized until Phase 5.

## Executive decision

Phase 2 code, Firestore rules, Emulator security tests (**11/11 passed**), and Flutter cross-tenant isolation tests (**4/4 passed**) are complete and verified locally. No production Firestore data, legacy top-level `/enterprise_documents`, or `biz_001` records have been migrated or modified in production.

**Recommendation: Phase 2 CLOSED (Baseline Frozen); Production Rollout remains No-Go until Phases 3–5 complete.** Independent Phase 2 security review PASSED with no new critical findings. **Phase 3 (Credential Security Cleanup & PIN Migration) is authorized to begin.**

## 1. Document Ownership Model

All tenant documents are strictly isolated under tenant-partitioned subcollections and local stores:

| Layer | Canonical Path / Key | Ownership & Access Boundary |
| --- | --- | --- |
| **Firestore Document Path** | `businesses/{businessId}/enterprise_documents/{docId}` | Must carry `businessId == {businessId}` and explicit `branchId` (`'ALL'` or branch ID). Legacy top-level `/enterprise_documents/{docId}` is denied (`allow read, write: if false`). |
| **Firestore Read Rule** | `hasTenantPermission(businessId, 'documents.read')` | Requires active server-issued `actorSession` custom claim, registered non-revoked device, `resource.data.businessId == businessId`, and `branchId == 'ALL'` or matching `token.branchId`. |
| **Firestore Write / Approve Rules** | `documents.write`, `documents.approve`, `documents.delete` | Enforces tenant and branch match on create/update/delete; transitioning `documentStatus` to `'approved'` requires `documents.approve` (`OWNER`). |
| **Local Offline Cache** | `DocumentRepository` (`tmg_enterprise_doc_cloud_v3`) & `AiDocumentHistoryService` (`ai_documents_{businessId}`) | Partitioned by `businessId`; `findByIdForTenant`, `saveNewVersion`, `restoreVersion`, `moveToRecycleBin`, `acquireEditLock`, `DocumentApprovalService`, `DocumentSharingService`, `DocumentTaskService`, and `DocumentGovernanceService` fail closed if `doc.businessId != user.businessId`. |

## 2. Three-Tier Shared Template & Library Model

| Tier | Storage Path / Source | Mutability & Scope | Purpose |
| --- | --- | --- | --- |
| **Tier 1: Global Platform Templates** | `/tmg_global_templates/{templateId}` & `GlobalTemplateLibrary.allTenTemplates` | **Platform-curated, read-only** (`allow read: if isSignedIn(); allow write: if false;`) | Standardized cross-industry starter templates containing zero tenant data. Instantiating a template creates a new tenant-owned document in Tier 3. |
| **Tier 2: Tenant Shared Templates** | `businesses/{businessId}/shared_templates/{templateId}` (`TenantSharedTemplateLibrary`) | **Tenant-isolated** (`templates.read` for members; `templates.manage` for `OWNER`) | Organization-specific reusable templates shared across branches of a single `businessId`, never visible to other tenants. |
| **Tier 3: Tenant-Owned Documents** | `businesses/{businessId}/enterprise_documents/{docId}` | **Tenant & branch scoped** (`documents.read` / `documents.write` / `documents.approve`) | Live operational SOPs, contracts, invoices, audit checklists, and AI-generated records belonging to one tenant. |

## 3. Elimination of `biz_001` Fallbacks & AI Knowledge Boundaries

- **Removed `biz_001` cross-tenant read exceptions:** `KnowledgeBaseService.searchDocuments()` and `EnterpriseDocumentCenterService.documentsForBusiness()` no longer permit `doc.businessId == 'biz_001'` or `user.isPlatformWide` client flags to bypass `doc.businessId == user.businessId`.
- **Removed hardcoded `biz_001` starter seeding:** Replaced global `biz_001` seed records in `DocumentRepository` with `seedTenantStarterKnowledgeBase(TmgUserContext user)`, which seeds starter SOPs strictly under `user.businessId` when that tenant initializes its workspace.
- **Branch-aware AI knowledge retrieval:** `KnowledgeBaseService` enforces both `doc.businessId == user.businessId` and branch scope (`user.branchId == 'ALL'` or matching `doc.branchId` or explicit active share grant) before returning documents to AI Center search or copilot context.

## 4. Existing-Document Migration Strategy (Pre-Production Gate)

No existing production documents have been modified. Before deploying Phase 2 rules to production:

1. **Read-Only Inventory:** Export and audit all legacy top-level `/enterprise_documents/*` documents and any records tagged with `businessId == 'biz_001'` or missing `branchId`.
2. **Ownership & Quarantine Classification:**
   - Map documents with verified `businessId` + verified `ownerUid` (from the approved Phase 1 tenant manifest) to `businesses/{businessId}/enterprise_documents/{docId}` with explicit `branchId` (defaulting to `'ALL'` only when verified tenant-wide).
   - Quarantine any legacy `biz_001` sample documents, orphaned documents, or unverified owner references into an admin-only offline archive; **never** expose them to live tenants.
3. **Idempotent Admin SDK Backfill & Dry Run:** Execute a dry-run migration script in staging, verify before/after counts and checksums, confirm negative cross-tenant tests pass, and obtain written sign-off before production apply.

## 5. Verification Evidence

| Validation Suite | Result | Coverage |
| --- | --- | --- |
| **Auth / Firestore / Functions Emulator Security Suite (`npm run test:security`)** | **11 passed, 0 failed** (`Runtime used: Node v24.20.0`; Node 20 validation not executed in the current environment) | Local demo project (`demo-tmg-security`) on host Node `v24.20.0` (`Using node@24 from host`); verifies Phase 1 auth/device/PIN/rate-limit invariants plus Phase 2 rules: denies legacy `/enterprise_documents`, isolates `businesses/{tenantA}/enterprise_documents` and `shared_templates` from `tenantB`, enforces branch scope (`br_1` vs `br_2`) and role permissions, and enforces read-only `/tmg_global_templates`. Node 20 runtime validation remains pending before deployment. |
| **Flutter Phase 2 Isolation & Document Cloud Tests (`test/phase2_document_isolation_test.dart`, `test/ai_center_document_cloud_test.dart`)** | **4 passed, 0 failed** (`00:09 +4: All tests passed!`) | Verifies zero `biz_001` leakage in `KnowledgeBaseService` and `EnterpriseDocumentCenterService`, branch-scoped retrieval, fail-closed cross-tenant mutations across all document services, 3-tier template isolation, and partitioned `AiDocumentHistoryService` Hive boxes. |
| **Flutter Static Analysis (`flutter analyze`)** | **0 issues found** | Full repository static analysis passes cleanly. |

## 6. Phase 2 Exit Gate Checklist

| Gate | Status |
| --- | --- |
| Tenant-owned document & 3-tier template model implemented | **Complete (Local)** |
| `biz_001` fallback and top-level `enterprise_documents` paths removed | **Complete (Local)** |
| Firestore rules and permissions updated (`functions/index.js`, `firestore.rules`) | **Complete (Local)** |
| Automated Emulator & Flutter cross-tenant isolation tests | **11/11 Emulator (Node v24.20.0) + 4/4 Flutter Passed** (Node 20 validation not executed in current environment) |
| Existing-document migration strategy documented | **Complete** |
| Independent Phase 2 security re-review | **PASSED** — Confirmed tenant-scoped document ownership, 3-tier template isolation, removal of `biz_001` fallbacks, branch scope enforcement, and fail-closed cross-tenant boundaries. |
| Phase 3–5 & Production Rollout | **Phase 3 Authorized / Production Rollout No-Go** |