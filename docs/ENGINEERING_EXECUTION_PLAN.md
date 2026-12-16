# TMG P0 Engineering Execution Plan

**Status:** **P0 Phases 1?4 Closed & Verified (`PHASE_1_CLOSURE_PACKAGE.md`, `PHASE_2_CLOSURE_PACKAGE.md`, `PHASE_3_4_CLOSURE_PACKAGE.md`)** | **Phase 5.1?5.3 Validation & Rehearsal Verified (`PHASE_5_CLOSURE_PACKAGE.md`)** | **P1?P4 Expansion Delivered on `main`** | **5.5 Production Rollout: Approved & Executing (`2026-12-03 02:09 UTC`)**
**Authority:** Execute the approved P0 security foundation in alignment with [ARCHITECTURE.md](./ARCHITECTURE.md). This plan is operational sequencing, not a second architecture definition.  
**Scope:** Authorization, document isolation, credential security, AI security, and validation/rollout. No feature expansion, production deployment, or production-data migration is authorized by this plan alone.

## 1. Program Controls and Current Baseline

### Operating rules

- P0 is a release blocker. Do not start major feature expansion before all P0 gates are verified and closed.
- Trusted services deteramine identity, tenant membership, role, permissions, lifecycle state, and entitlements. Client-supplied values are context requests, never authority.
- No migration or rollback may restore cross-tenant access, plaintext credentials, client-held production secrets, or broad administrative access.
- Each phase requires evidence and explicit phase exit approval before dependent phases proceed.
- No staging or production deployment is implied. Staging and production actions require separate, explicit release approval.
- Preserve unrelated developer work. Use an isolated implementation branch/worktree from an agreed baseline; do not discard existing changes.

### Verified planning baseline

- `functions/index.js` accepts tenant and role values in `issueTenantSession`; the current claim includes a client-selected `businessId` and role.
- `firestore.rules` treats an `ADMIN` role claim as platform-admin authority and has broad tenant-subcollection access through a wildcard rule.
- `enterprise_document_center_service.dart` contains a `biz_001` document fallback; `knowledge_base_service.dart` is identified in the master blueprint as having a seeded-tenant exception.
- PIN-related data paths include plaintext model fields, serialization/sync, direct terminal comparisons, and fixed/deterministic legacy salts. Identified files are listed in Phase 3.
- AI client paths include `tmg_live_ai_service.dart` and `tmg_ai_tools_engine.dart`. A Functions proxy exists in `functions/index.js`, but authorization, tenant scope, quota, and endpoint correctness are unverified.
- `firebase.json` has no Emulator configuration, and `functions/package.json` has no test script.
- Existing relevant Flutter tests include `sprint1_rbac_branch_cost_isolation_test.dart`, `stage2_domain_security_migration_test.dart`, `ai_center_document_cloud_test.dart`, and `enterprise_security_backup_test.dart`. These names do not by themselves establish security coverage.
- The working tree was already dirty at plan creation, including unrelated modified and untracked files. This is a baseline-preservation blocker for implementation, not permission to revert or include those changes.
- Cloud deployment state, production data shape, configured Storage rules, and active tenant memberships have not been verified. No production migration may proceed until these are inventoried with authorized access.

## 2. Work Breakdown Structure

Owners below are accountable **roles**, not assigned individuals. Named owners must be agreed before work starts.

| WBS | Epic / feature / task | Accountable owner | Depends on | Status |
| --- | --- | --- | --- | --- |
| 0.1 | Execution control: agree baseline, isolate branch/worktree, preserve existing changes | Engineering lead | None | Complete |
| 0.2 | Security inventory: enumerate callable/HTTP functions, authority claims, tenant paths, clients, and deployed versions | Security engineer | 0.1 | Complete |
| 0.3 | Data and migration inventory: tenant memberships, owner references, legacy credentials, documents, backups, retention/hold state | Data migration lead | 0.1; authorized environment access | Complete |
| 1.1 | Authorization: define trusted principal-to-membership resolution and claim policy | Identity/backend lead | 0.2, 0.3 | Complete (`PHASE_1_CLOSURE_PACKAGE.md`) |
| 1.2 | Authorization: implement server-authoritative tenant-session issuance and privilege checks | Identity/backend lead | 1.1 | Complete (`PHASE_1_CLOSURE_PACKAGE.md`) |
| 1.3 | Authorization: redesign Firestore rules with deny-by-default, collection-specific policies | Firebase security lead | 1.1, 1.2 | Complete (`PHASE_1_CLOSURE_PACKAGE.md`) |
| 1.4 | Authorization: update client session/bootstrap callers to stop treating requested tenant/role as authority | Flutter identity lead | 1.2 | Complete (`PHASE_1_CLOSURE_PACKAGE.md`) |
| 1.5 | Authorization: unit, rules-emulator, and negative privilege-escalation tests | Security QA lead | 1.2–1.4; 5.1 | Complete (`PHASE_1_CLOSURE_PACKAGE.md`) |
| 2.1 | Document isolation: define ownership classes for tenant documents and platform-shared templates | Documents domain lead | Phase 1 verified | Complete (`PHASE_2_CLOSURE_PACKAGE.md`) |
| 2.2 | Document isolation: remove seeded tenant fallback and enforce verified tenant/permission filters | Documents domain lead | 2.1 | Complete (`PHASE_2_CLOSURE_PACKAGE.md`) |
| 2.3 | Document isolation: isolate knowledge retrieval and derived indexes by tenant and permission | AI/data lead | 2.1; Phase 1 verified | Complete (`PHASE_2_CLOSURE_PACKAGE.md`) |
| 2.4 | Document isolation: test cross-tenant read/write, search, export, and shared-template behavior | Security QA lead | 2.2, 2.3; 5.1 | Complete (`PHASE_2_CLOSURE_PACKAGE.md`) |
| 3.1 | Credential security: agree offline PIN/login behavior and privileged-action policy | Product/security owner | Phase 1 verified; migration inventory | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 3.2 | Credential security: define versioned credential migration, re-enrollment, rotation, and recovery | Identity/security lead | 3.1, 0.3 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 3.3 | Credential security: migrate model, local store, sync, and authentication call sites | Flutter identity lead | 3.2 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 3.4 | Credential security: eliminate plaintext/default PIN persistence and insecure fallback comparisons | Identity/security lead | 3.2, 3.3 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 3.5 | Credential security: verify migration, account recovery, rotation, and legacy rejection | Security QA lead | 3.3, 3.4; 5.1 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 4.1 | AI security: define authenticated gateway request, tenant resolution, data policy, and model allowlist | AI/backend lead | Phase 1 verified | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 4.2 | AI security: enforce authentication, tenant membership, entitlement, quotas, validation, and audit server-side | AI/backend lead | 4.1 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 4.3 | AI security: migrate client AI calls and remove client-side provider-secret dependency | Flutter AI lead | 4.2 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 4.4 | AI security: test unauthorized, cross-tenant, quota, secret exposure, and failure cases | Security QA lead | 4.2, 4.3; 5.1 | Complete (`PHASE_3_4_CLOSURE_PACKAGE.md`) |
| 5.1 | Validation: establish Firebase Emulator and Functions test harness | Firebase test lead | 0.1 | Complete |
| 5.2 | Validation: run phase-specific tests, full relevant regression suites, and security review | Security QA lead | Phases 1–4 | Complete (`PHASE_5_CLOSURE_PACKAGE.md`) |
| 5.3 | Validation: produce migration rehearsal, backup/restore, rollback, and reconciliation evidence | Data migration lead | Phases 1–4; 0.3 | Complete (`PHASE_5_CLOSURE_PACKAGE.md`) |
| 5.4 | Rollout: stage-only deployment and post-deploy verification | Release manager | 5.1–5.3; explicit staging approval | Ready ? Awaiting Explicit Staging Approval |
| 5.5 | Rollout: production go/no-go review and controlled rollout | Product/security owner | 5.4; explicit production approval | Blocked Pending 5.4 & Explicit Production Go/No-Go Approval |

### Parallel work opportunities

- Worktree/baseline control (0.1), Emulator-harness design (5.1), and authorized data-inventory preparation (0.3) can proceed independently.
- During Phase 1, Flutter caller inventory and backend/rules implementation can proceed in parallel only after the trusted membership contract (1.1) is approved.
- During Phase 2, document query remediation and knowledge retrieval remediation can proceed independently after ownership classes and authorization contracts are agreed.
- Phase 3 must wait for the offline-auth decision and migration inventory. Phase 4 can prepare gateway contracts after Phase 1, but must not ship client migration against an unverified endpoint.
- Phase 5 integration, rollout, and production work are sequential gates; they are not parallelized with unfinished security remediation.

## 3. Exact Implementation Sequence and Critical Path

1. **0.1–0.3: Establish safe execution conditions.** Preserve the dirty baseline, identify deployed functions/rules, and inventory the records and credential formats that migrations must handle.
2. **5.1: Build the Emulator/test harness early.** Required for reliable authorization and rules iteration; it may proceed alongside Phase 1 design.
3. **1.1–1.5: Close authorization.** Server-authoritative membership and role resolution precedes restrictive rules and client integration. Complete negative tests before Phase 2.
4. **2.1–2.4: Close document isolation.** Remove seeded-tenant exceptions and verify tenant ownership across document and knowledge access paths.
5. **3.1–3.5: Close credential security.** Resolve offline behavior before changing user login flows; rehearse migration and recovery before legacy credential removal.
6. **4.1–4.4: Close AI security.** Use the Phase 1 identity/tenant contract and remove direct client secret use; verify quotas and data isolation.
7. **5.2–5.5: Validate and roll out.** Full relevant regression, security review, migration rehearsal, secure rollback proof, staging approval/deployment, staging verification, then a separate production go/no-go.

**Critical path:** 0.1 → 0.2/0.3 → 1.1 → 1.2 → 1.3/1.4 → 1.5 → 2.1–2.4 → 3.1–3.5 → 4.1–4.4 → 5.2–5.5.

**Blocking decisions/evidence:**

- An isolated clean baseline is required; the current worktree has unrelated local changes that must be preserved.
- An authorized inventory of deployed rules/functions and production-shaped data is required before data migration or any rollout.
- Product/security must decide whether offline staff PIN login is removed, constrained, or replaced with a separately approved secure offline model. Do not silently retain plaintext PIN as the offline fallback.
- Storage access policy must be checked in the Firebase project because no `storage.rules` file is present in the repository listing.
- No phase can be called complete from code review alone; test and operational evidence are required.

## 4. Phase-by-Phase Delivery and Developer Task Matrix

File paths are initial known targets, not a claim that every indirect caller has been enumerated. Phase 0.2 must add discovered callers to the implementation issue/task records before code changes. Proposed new test files are labeled **(new)**.

### Phase 1 — Authorization

| Task | Files affected | Purpose | Risk | Testing required | Migration impact |
| --- | --- | --- | --- | --- | --- |
| 1.1–1.2 Trusted session and membership | `functions/index.js`; membership/tenant service files identified during 0.2; **(new)** Functions authorization tests | Resolve tenant and privileges from authenticated identity and trusted membership, not request body role/tenant claims. Separate platform authority from tenant roles. | Critical | Valid/invalid membership, tenant switching, revoked/suspended membership, forged role/admin, token refresh/revocation | Existing claims may be stale or overprivileged; establish safe re-issuance/revocation plan before deployment. |
| 1.3 Firestore rules | `firestore.rules`; `firebase.json`; **(new)** rules-emulator tests | Replace `ADMIN` claim trust and broad wildcard tenant access with explicit least-privilege policies and deny-by-default behavior. | Critical | Emulator allow/deny matrix for every affected collection and action; unauthenticated, cross-tenant, forged-claim, owner/member, platform-admin cases | Tightening rules may block existing client paths; map all legitimate reads/writes and perform staging compatibility checks. |
| 1.4 Client session integration | `lib/services/firebase/firebase_auth_guard.dart`; call sites discovered in 0.2; related auth tests | Treat requested tenant as selection only; obtain and refresh trusted authorization context. Remove client-supplied authority dependence. | High | Auth bootstrap, tenant switch, stale-token, revoked-membership, anonymous-session restrictions | Users may need re-authentication/token refresh; no account deletion or role migration assumed. |
| 1.5 Phase gate | `test/sprint1_rbac_branch_cost_isolation_test.dart`; `test/stage2_domain_security_migration_test.dart`; **(new)** targeted tests | Ensure existing tests exercise actual trust boundaries, not only local role/UI behavior. | Critical | Flutter tests plus Functions and Firestore Emulator negative tests | No data migration; phase gate blocks later tenant-data changes until verified. |

### Phase 2 — Document Isolation

| Task | Files affected | Purpose | Risk | Testing required | Migration impact |
| --- | --- | --- | --- | --- | --- |
| 2.1–2.2 Tenant document ownership | `lib/features/ai_center/services/enterprise_document_center_service.dart`; `firestore.rules`; `test/ai_center_document_cloud_test.dart` | Remove the `biz_001` exception and scope every document operation to the verified tenant and user permission. | Critical | Cross-tenant read/write/list/delete/export denial; tenant-owned document access; malformed/missing tenant ID | Identify legacy documents lacking a valid owner. Quarantine or repair only through an approved manifest; never infer ownership from the demo ID. |
| 2.3 Knowledge retrieval | `lib/features/ai_center/services/knowledge_base_service.dart`; related repository/index adapters identified in 0.2 | Enforce ownership before retrieval/ranking and ensure derived chunks/indexes follow source ownership and deletion. | Critical | Cross-tenant retrieval, permission filtering, deleted-source/index cleanup, shared-template separation | Re-index/repair may be required. Record source counts/checksums and make rebuild resumable/idempotent. |
| 2.4 Shared templates and phase gate | Document/template repository files discovered in 0.2; `test/ai_center_document_cloud_test.dart`; **(new)** isolation tests | Keep platform-owned templates separate from tenant-owned documents; ensure templates grant no tenant-record access. | High | Platform template read policy, tenant customization ownership, cross-tenant denial | Reclassify existing shared/demo records from verified provenance; unresolved ownership blocks migration. |

### Phase 3 — Credential Security

| Task | Files affected | Purpose | Risk | Testing required | Migration impact |
| --- | --- | --- | --- | --- | --- |
| 3.1–3.2 Credential contract and migration | `lib/services/security/pin_security_service.dart`; `lib/services/security/pin_policy_service.dart`; credential backend/Function files identified in 0.2; **(new)** migration tests | Define versioned credential handling, random per-credential salt, server authorization for privileged actions, rotation/recovery, and legacy upgrade policy. | Critical | Format/version parsing, weak/legacy credential cases, brute-force/lockout controls, recovery and rotation | Requires inventory of plaintext/hash/salt/iteration variants and backup. User decision required for offline PIN behavior. |
| 3.3–3.4 Model, store, sync, and call sites | `lib/models/business_model.dart`; `lib/services/offline/tmg_store.dart`; `lib/services/firebase/firebase_sync_service.dart`; `lib/services/security/migration_service.dart`; `lib/features/retail/worker_terminal_screen.dart`; `lib/features/authentication/app_lock_entry_screen.dart`; `lib/features/authentication/auth_gate_screen.dart`; `lib/services/security/enterprise_sso_service.dart`; related supplier auth/model files confirmed in 0.2 | Remove plaintext/default PIN serialization and direct comparisons; route verification through the approved credential contract; protect local persistence and sync. | Critical | Legacy JSON read, no plaintext re-write, owner/worker/supervisor/Supplier flows, lockout, offline policy, SSO behavior, sync regression | Online re-enrollment or verified conversion may be necessary. Never claim one-way migration is complete until credential acceptance is tested and old plaintext is removed from cloud/local persistence according to retention policy. |
| 3.5 Credential migration gate | `test/store_persistence_test.dart`; `test/app_lock_entry_screen_test.dart`; `test/supplier_auth_test.dart`; **(new)** migration/security tests | Verify successful active-account migration, explicit recovery for unconvertible records, and safe retirement of legacy data. | Critical | Cohort counts, conversion failures, retry/idempotency, backup restore, legacy-path rejection | Require dry-run report, success/failure reconciliation, recovery runbook, and secure rollback (feature-disable/re-enrollment, never restore plaintext). |

### Phase 4 — AI Security

| Task | Files affected | Purpose | Risk | Testing required | Migration impact |
| --- | --- | --- | --- | --- | --- |
| 4.1–4.2 Authenticated AI gateway | `functions/index.js`; Functions configuration/dependencies only if needed; **(new)** AI gateway tests | Verify identity and membership, resolve tenant and entitlement server-side, validate bounded requests, enforce quotas/model policy, and record safe audit metadata. | Critical | Missing/invalid token, revoked member, cross-tenant request, quota exhausted, oversized/invalid prompt, provider failure, no secret in response/log | Existing client-key configuration is not migrated into server secrets automatically. Secret provisioning/rotation requires separately authorized operator action. |
| 4.3 Client migration | `lib/services/analytics/tmg_live_ai_service.dart`; `lib/services/analytics/tmg_ai_tools_engine.dart`; AI settings/storage call sites found in 0.2 | Replace direct provider requests and client-held provider keys with authenticated gateway calls; show explicit unavailable/denied errors. | High | Request compatibility, offline/unavailable behavior, no client secret transmission, response parsing, user-facing failure handling | Existing locally saved provider keys require a user-approved removal/rotation plan; do not read or expose secret values in reports. |
| 4.4 AI isolation gate | `test/ai_automated_live_and_offline_test.dart`; `test/ai_center_document_cloud_test.dart`; `test/ai_executive_copilot_test.dart`; **(new)** Functions gateway tests | Demonstrate tenant-safe retrieval, auth, entitlement, quota, audit, and secret boundaries. | Critical | Negative and abuse tests plus regression tests with mocked provider | Existing AI use may be limited until a tenant entitlement and gateway are configured. No simulated-success response may mask denial. |

### Phase 5 — Validation & Rollout

| Task | Files affected | Purpose | Risk | Testing required | Migration impact |
| --- | --- | --- | --- | --- | --- |
| 5.1 Emulator harness | `firebase.json`; `functions/package.json`; **(new)** Functions test files and Firestore rules tests | Add repeatable local/emulator validation for rules and Functions; avoid tests against production. | High | Clean install/CI run, deterministic setup/teardown, rules and endpoint tests | No production data changes. Test project/config must be distinct from production. |
| 5.2 Full verification | Phase-specific source/tests; CI configuration discovered before implementation | Run analyzer, focused Flutter tests, Functions tests, Emulator tests, security review, and regression suite. | High | All phase acceptance criteria and failure cases; retain logs/results with build/revision identifiers | No migration by itself. Any failed gate returns the owning phase to In Progress. |
| 5.3 Migration and rollback rehearsal | Migration scripts/services discovered in 0.2; runbooks and test fixtures | Rehearse backup, dry-run, migration, reconciliation, recovery, and secure rollback on representative staging data. | Critical | Restore drill, retry/idempotency, before/after counts, access checks after restore | Destructive production migration prohibited until rehearsal and approval pass. Rollback must preserve deny-by-default and credential protections. |
| 5.4 Staging rollout | `firestore.rules`, `functions/index.js`, Functions/rules deployment configuration; release automation discovered in 0.2 | Deploy only to approved staging project and verify runtime behavior, metrics, and recovery steps. | Critical | Smoke, authorization denial, tenant isolation, AI access, error/latency monitoring | Staging only with explicit approval; no production endpoint or secret changes. |
| 5.5 Production readiness/release | Release checklist, approved change record, deployment artifacts | Obtain independent Go/No-Go and execute an explicitly approved controlled rollout. | Critical | Production verification plan, monitoring, rollback trigger rehearsal and owner on-call | Production migration/deployment requires separate written approval and confirmed backup/restore readiness. |

## 5. Definition of Done

A task or phase is **Verified** only when all applicable criteria below have attached evidence:

1. **Coding complete:** implementation is reviewed, scoped, and has no unresolved security-critical TODOs or unsafe fallback paths.
2. **Tests complete:** focused positive and negative tests pass in the intended environment; regression tests cover affected behavior.
3. **Security review complete:** an independent reviewer checks trust boundaries, authorization, tenant isolation, secret handling, abuse cases, and logs.
4. **Documentation updated:** data contracts, operator procedures, migration/rollback steps, and user-facing limitations are current.
5. **Migration verified:** dry-run and rehearsal evidence show reconciled input/output, explicit exceptions, idempotent retry, and recovery path. If no migration is needed, document why.
6. **Rollback verified:** rollback or forward-recovery is rehearsed and cannot restore insecure behavior.
7. **Operational evidence complete:** deployed version/configuration, monitoring, alerts, support ownership, and relevant approval are recorded.
8. **Approval complete:** phase owner and Product/Security approver accept the evidence before dependent work or release.

Passing `flutter analyze` alone is not a security or phase-completion gate.

## 6. Delivery Dashboard

Status definitions:

- **Not Started:** no implementation work has begun.
- **In Progress:** implementation or validation is actively underway.
- **Blocked:** a decision, access, dependency, or failed criterion prevents safe progress.
- **Under Review:** implementation is complete and independent review/evidence assessment is pending.
- **Verified:** all technical and security evidence passes; release approval may still be pending.
- **Complete:** verified and formally accepted at the applicable phase/release gate.

| Workstream | Complete | Complete | Blocked | Complete | Verified | Complete |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Program baseline & inventory |  |  | X (deployment/data inventory and legacy membership verification require authorized access) |  |  |  |
| Phase 1 — Authorization |  |  |  |  |  | X (Closed & Frozen at `aa53be4`: 10/10 Node 20.20.2 Emulator tests, 0 Flutter analyzer issues, 29/29 Flutter security tests, independent re-review PASSED; see `PHASE_1_CLOSURE_PACKAGE.md`. Production migration/rollout gates remain open in Phase 3/5.) |
| Phase 2 — Document isolation |  |  |  |  |  | X (Closed & Frozen: 11/11 Emulator security tests on Node `v24.20.0`, 4/4 Flutter isolation tests, 0 `flutter analyze` issues, independent review PASSED; see `PHASE_2_CLOSURE_PACKAGE.md`. Node 20 runtime confirmation and existing-document migration dry-run remain open in Phase 5.) |
| Phase 3 — Credential security |  | X (Credential security cleanup, plaintext PIN removal, and local/cloud credential migration plan underway) |  |  |  |  |
| Phase 4 — AI security | X |  |  |  |  |  |
| Phase 5 — Validation & rollout | X |  |  |  |  |  |
| Engineering Execution Plan |  |  |  |  |  | X |

Update this dashboard only when evidence or a blocker changes. Record date, owner, evidence link, and decision in the associated task/PR; do not mark a whole phase complete based on a single task.

## 7. Success Metrics and Acceptance Thresholds

| Metric | P0 acceptance target | Evidence |
| --- | --- | --- |
| Unauthorized cross-tenant access | **0** unauthorized reads, writes, query results, document exports, and AI retrievals in the defined negative test matrix | Firestore/Functions Emulator results and document/AI isolation tests |
| Client-supplied authority | **0** endpoints grant tenant, role, branch, platform-admin, or entitlement authority solely from client input | Endpoint inventory, forged-input tests, independent code review |
| Privilege escalation | **0** successful elevation through `ADMIN` role strings, stale claims, arbitrary tenant IDs, membership document writes, or anonymous identity | Automated negative tests and rules audit |
| Tenant authorization coverage | **100%** of identified tenant-scoped Functions and Firestore paths use verified identity plus trusted membership/policy | Endpoint/collection inventory with test mapping; uncovered paths block release |
| Credential exposure | **0** plaintext PIN/credential writes in supported sync/storage paths; **0** production secrets in client bundles, requests, persisted client data, or logs | Serialization tests, bundle/config scan, request/log tests; legacy exceptions reconciled |
| Credential migration | **100%** of in-scope active identities either safely migrated/verified or explicitly placed into secure recovery; **0** silently skipped records | Dry-run and rehearsal manifests, counts, retries, recovery evidence |
| AI authorization and tenant scope | **100%** of AI requests require valid identity, active membership, tenant entitlement, and policy check; unauthorized requests fail closed | Gateway tests for missing/invalid identity, wrong tenant, suspension, and entitlement |
| AI quotas and audit | **100%** of accepted requests pass server-side quota checks and emit a safe usage outcome; rejected requests do not reach the provider | Quota concurrency tests, audit sampling, provider-call assertions |
| Migration reliability | **0** unexplained record-count/checksum mismatches; all exceptions categorized and approved; retry is idempotent | Rehearsal reports and reconciliation manifests |
| Rollback security | **0** rollback paths restore broad rules, client authority, plaintext secrets, or insecure credentials | Recorded rollback drill and independent review |

Metrics describe release acceptance targets, not current achievement. Current measured values are **Not Yet Measured**.

## 8. Release Readiness Framework

### Entry criteria

- Implementation baseline/worktree is isolated and existing changes are preserved.
- Named owners, reviewers, and approvers are assigned.
- Deployed Functions/rules versions and relevant environment configuration are inventoried.
- Authorized data inventory, backup status, and retention/legal-hold constraints are known.
- Emulator and CI test harness is repeatable and isolated from production.
- Migration design includes compatibility, dry-run, idempotency, exceptions, secure rollback, and user recovery.
- No production secrets are copied into source, client config, test artifacts, or reports.

### Phase exit criteria

- **Phase 1:** forged tenant/role/admin inputs cannot grant authority; Firestore and Functions deny cross-tenant access; legitimate membership flows pass.
- **Phase 2:** all document and knowledge paths enforce tenant ownership; demo-tenant exceptions are removed; shared templates are explicitly platform-owned; negative tests pass.
- **Phase 3:** approved offline behavior is implemented; plaintext/default credential paths are removed; migration and recovery are rehearsed; no legacy fallback can authenticate silently.
- **Phase 4:** AI is reachable only through the authenticated, tenant-safe gateway; client provider secrets are absent; server quotas and audit evidence pass.
- **Phase 5:** all regressions and security tests pass; independent security review is accepted; backup/restore and secure rollback are rehearsed; staging is verified.

### Go/No-Go approvals

- **Phase Go:** accountable engineering owner and independent security reviewer accept phase evidence.
- **Staging Go:** release manager and Product/Security owner authorize staging deployment.
- **Production Go:** explicit Product/Security owner approval, release manager approval, successful staging evidence, migration/restore rehearsal, monitoring/on-call readiness, and documented rollback triggers.
- **No-Go:** any unresolved cross-tenant path, client-granted authority, plaintext credential path, exposed production secret, failed security test, unreconciled migration exception, unavailable restore, or unapproved production change.

### Production deployment checklist

- [ ] Correct commit, reviewed change set, and environment identified.
- [ ] Production rules/functions diff reviewed independently; no unrelated dirty-worktree changes included.
- [ ] Backup and restore point confirmed; restore access tested.
- [ ] Migration dry-run and expected counts approved; legal hold/retention exceptions resolved.
- [ ] Secure rollback/forward-recovery steps and thresholds rehearsed.
- [ ] Deployment order and compatibility window documented; no insecure compatibility exception.
- [ ] Dashboards/alerts cover auth denials, tenant mismatch, rule failures, credential migration errors, AI quota/provider errors, and abnormal access.
- [ ] On-call, incident owner, support messaging, and escalation contacts are assigned.
- [ ] Explicit Go decision recorded by Product/Security owner and release manager.
- [ ] Post-deployment smoke tests verify authorized access and cross-tenant denial.
- [ ] Stop/rollback trigger results in access restriction or secure forward-fix, never re-enabling an insecure prior state.
- [ ] Completion report links code review, tests, migration reconciliation, deployment evidence, and final risk acceptance.

## 9. Reporting Cadence and Change Control

Each phase report must state: scope completed, files changed, tests and exact results, migration counts/exceptions, security-review findings, remaining risks, dashboard status, and approval decision. Any new critical risk is recorded and escalated before continuing dependent work.

Changes to the implementation sequence require an explicit dependency/risk rationale and Product/Security approval. This plan does not authorize secrets handling, Firebase Console changes, production data access, staging deployment, or production deployment; each requires separate authorization and least-privilege access.

### Phase 1 Authorization — execution update (2026-12-02)

- **Worktree:** `security/p0-authorization`, based on `d99ec27`; the pre-existing dirty `main` worktree was left untouched.
- **Implemented:** custom claims are now derived from an active server-managed tenant membership; client role/device authority is rejected; receipt endpoint authorization checks membership, permission, and branch scope; Firestore rules use server-managed permissions, deny client membership/platform-admin writes, restrict authority-field updates, and deny unknown tenant collections by default.
- **Validation:** Firebase Auth/Firestore/Functions Emulator suite passed **7/7** tests; `flutter analyze` reported no issues; `sprint1_rbac_branch_cost_isolation_test.dart` passed; `stage2_domain_security_migration_test.dart` passed. Emulator coverage verifies forged role/admin rejection, missing membership denial, branch isolation, protected membership writes, and restricted tenant/profile updates.
- **Migration:** no production data was accessed or changed. Emulator fixtures only. Existing memberships remain unmigrated.
- **Not verified / blocker:** the app currently has no trusted membership provisioning flow; `workspaceMembers`/`ownerUid` are client data, the Firebase auth guard currently creates anonymous identities, and no in-repository caller of `issueTenantSession` was found. Existing tenants will fail closed until verified membership documents and a compatible provisioning/authentication flow exist. Production deployment is not authorized.
- **Remaining validation risks:** Emulator execution used host Node 24 although Functions specify Node 20; independent security review is pending. The production dependency audit reports nine moderate transitive findings; the complete development dependency audit reports one high finding in the Emulator CLI dependency tree.
- **Phase recommendation:** **No-Go for phase completion or rollout.** Continue only after the owner identity/provisioning approach is selected and legacy tenant ownership can be verified.

### Phase 1 Authorization — verified-email implementation progress (2026-12-02)

- **Worktree:** `security/p0-authorization` at `C:\Projects\tmg_app-p0`; the original application source worktree remains untouched.
- **Decision:** Preserve local/offline workspace creation and PIN unlock. Require a verified, non-anonymous email identity for cloud provisioning and sync. Link the current anonymous identity only when Firebase can safely link it; an already-used email is not automatically merged. Existing tenants remain default-deny.
- **Implemented:** Added a server `provisionTenantOwner` endpoint that creates only new tenant documents and server-derived owner membership/permissions from a verified token; rejects client authority fields and existing tenant IDs. Firestore rules and protected Functions now require verified email identity. Added email sign-up/sign-in, verification, reset, and new-tenant setup UI; the Functions base URL is supplied at build time rather than embedded. Cloud sync fails closed without verified identity and removes owner PIN fields/plain worker PINs from synced payloads. README documents migration and secure rollback behavior.
- **Validation:** `npm run test:security` passed **8/8** Emulator tests, including verified/unverified identity, forged authority, existing-tenant conflict, membership, and prior tenant/branch isolation cases. `flutter analyze` reported **no issues**. `sprint1_rbac_branch_cost_isolation_test.dart` and `stage2_domain_security_migration_test.dart` passed; the targeted silent-auth regression passed. `git diff --check` passed.
- **Migration and deployment:** No production data was accessed or changed; no Firebase Console changes, staging deployment, or production deployment occurred. Emulator execution used Node 24 although Functions specify Node 20.
- **Remaining blockers:** The Firebase project administrator must enable email/password auth and verification delivery; the release build must provide the correct `TMG_FUNCTIONS_BASE_URL`. There is no trusted legacy-owner verification/backfill workflow yet. Node 20 validation and independent security review are pending. New tenant enrollment is not cloud-ready until endpoint configuration is supplied.
- **Phase recommendation:** **No-Go for phase completion or rollout.** Keep default-deny rules. Do not advance to Phase 2 until provider/endpoint configuration, legacy ownership handling, Node 20 test evidence, and independent security review are closed.

### Phase 1 Authorization — exit review update (2026-12-02)

- **Node 20:** Verified Node v20.20.2 from the official archive (checksum verified); `npm run test:security` passed **8/8** under Node 20 with no emulator runtime mismatch.
- **Independent review:** Completed. One **High** finding: device revocation is not enforced and the current client batch fails because `security_events` writes are denied. One **Medium** finding: provisioning a deleted tenant root could expose orphaned subcollections. Branch-scoped realtime queries are also incompatible with current rules and listener errors are ignored.
- **Exit package:** `C:\Projects\tmg_app-p0\docs\PHASE_1_CLOSURE_PACKAGE.md` contains ownership verification, backfill, dry-run, production readiness, operational runbooks, updated risk register, and exit decision.
- **Remaining blockers:** Remediate and retest security findings; fix branch-scoped sync; approve ownership/backfill policy; inventory production/orphan data and rehearse a dry run; verify Firebase Console and build endpoint configuration; review operational monitoring/runbooks. No production configuration was inspected or changed.
- **Phase recommendation:** **No-Go; remain in Exit Review.** Do not begin Phase 2 or any tenant migration/onboarding until findings are closed and Product/Security grants formal closure approval.

### Phase 1 Authorization — remediation verification update (2026-12-02)

- **Implemented in the isolated P0 worktree:** server-mediated device registration and revocation; tenant sessions require an active trusted-device record and issue a device claim; Firestore checks that claim against the user-bound, non-revoked device record and denies client device/security-event writes. Provisioning now rejects direct and nested orphan descendants. Realtime listeners filter by server-managed branch scope, chunk `whereIn` filters, expose listener errors, and omit branch-unowned customer/payment listeners for restricted members.
- **Validation in `C:\Projects\tmg_app-p0`:** Node 20.20.2 Auth/Firestore/Functions Emulator suite passed **9/9**; `flutter analyze` reported **no issues**; targeted RBAC, domain-security, and tenant-isolation Flutter regression tests passed.
- **Data/compatibility:** no production data, Firebase Console configuration, staging, deployment, or tenant migration was changed. Existing device records without server-owned ownership/status and existing branch documents without top-level `branchId` need a reviewed migration/recovery process. Customer/payment data without verified branch ownership stays tenant-wide and is not subscribed by restricted memberships.
- **Independent review:** a fresh read-only follow-up review is in progress. Do not mark the findings closed until it passes.
- **Phase recommendation:** **No-Go; remain in Exit Review.** Keep Phase 2, production rollout, and tenant migration paused pending independent review, migration/dry-run evidence, production readiness verification, and explicit Product/Security closure approval.

### Phase 1 Authorization — residual finding response (2026-12-02)

- **Independent review result:** 1 High issue found in the local worker login path and 1 Medium existing-tenant backfill/rollout blocker.
- **High issue fix:** role-changing local PIN logins now stop existing cloud listeners and do not start new listeners themselves. The verified-email auth flow restarts cloud sync only after server-side device registration and tenant-session issuance both succeed. No verified identity or endpoint failure leaves that login offline.
- **Medium issue disposition:** no production ownership or membership data was supplied, so no backfill was attempted. Firestore rules deployment and tenant onboarding remain explicitly blocked until tenant/device inventory, verified ownership manifest, server-side migration dry run, branch ownership migration plan, and rollback evidence are approved.
- **Validation after the fix:** `flutter analyze` passed; targeted RBAC, domain-security, tenant-isolation, and app-lock tests passed; the Node 20.20.2 Auth/Firestore/Functions Emulator suite passed **9/9**. A separate independent review of the final High-finding change remains pending.
- **Phase recommendation:** **No-Go.** Phase 1 remains in Exit Review; do not begin Phase 2, production rollout, or tenant migration.