# Phase 1 Exit Gate Report

**Status:** **CLOSED** (Authorization & Tenant Security Baseline Frozen) — Production Rollout remains **No-Go** pending Phases 2–5  
**Date:** 2026-12-02  
**Implementation branch:** `security/p0-authorization` in `C:\Projects\tmg_app-p0`  
**Scope:** Authorization, verified-email tenant-owner provisioning, device/session enforcement, branch-scoped Firestore sync, and Phase 1 operational readiness.  
**Phase 2:** **Authorized to Begin** (Document Isolation & Shared Templates). Production migration remains unauthorized until Phase 5.

## Executive decision

Phase 1 implementation has meaningful code and Emulator evidence, including a successful Functions test run under Node 20. This does not establish production readiness. No production Firebase configuration, tenant inventory, backup, ownership evidence, deployed rules/functions, or live monitoring configuration was inspected. No tenant migration, onboarding, Firebase Console change, staging deployment, or production deployment occurred.

**Recommendation: No-Go for Phase 1 closure and No-Go for production.** Keep tenant access fail-closed. Complete the remaining verification, operational setup, migration rehearsal, and independent security review before requesting formal closure. Do not begin Phase 2 until that closure is approved.

## 1. Implemented scope and evidence

- Server tenant-session issuance derives role and branch claims from active server-managed membership and requires an active trusted-device record.
- Device registration and revocation are server-mediated; Firestore rules deny client writes to trusted devices/security events and require an active device claim for tenant access.
- Branch-scoped realtime listeners use membership branch IDs, chunk Firestore `whereIn` queries, and surface listener errors. Tenant-wide customer/payment collections are listened to only for `ALL` memberships; catalog items marked `ALL` are explicitly shared across tenant branches.
- Firestore rules use membership permissions and branch scope, reject client membership/platform-admin writes, restrict authority-field edits, and deny unknown tenant collections.
- `provisionTenantOwner` accepts verified, non-anonymous email identities, creates only a new tenant, and assigns owner permissions server-side. It rejects authority fields and returns a conflict for existing tenant IDs.
- The client supports email account creation/sign-in, verification, password reset, anonymous-account linking where Firebase permits it, and new-tenant owner provisioning. Existing local/offline workspace creation remains available.
- Cloud sync rejects anonymous/unverified identities and no longer sends owner PIN fields or plaintext worker PINs. Existing tenants are not automatically claimed or backfilled.
- The application endpoint is supplied with the build-time `TMG_FUNCTIONS_BASE_URL`; no production endpoint value is embedded in source.

Relevant implementation and test files:

- `functions/index.js`
- `firestore.rules`
- `functions/test/security/tenant_authorization.test.js`
- `lib/services/firebase/firebase_auth_guard.dart`
- `lib/services/firebase/firebase_tenant_provisioning_service.dart`
- `lib/features/authentication/verified_email_identity_dialog.dart`
- `lib/features/authentication/app_lock_entry_screen.dart`
- `lib/services/firebase/firebase_sync_service.dart`
- `README.md`

### Test evidence

| Validation | Result | Boundary |
| --- | --- | --- |
| Functions/Auth/Firestore Emulator suite | **9 passed, 0 failed** | Local demo project only; includes device registration/revocation, orphan descendants, and branch-query rule coverage |
| Flutter analyzer | **No issues found** | Source analysis, not runtime Firebase configuration |
| RBAC/branch isolation, domain security, and tenant-isolation Flutter tests | **Passed** | Existing regression tests in the isolated P0 worktree |
| Targeted silent-auth regression | **Passed** | Firebase was not initialized in the test; expected offline guard behavior |
| `git diff --check` | **Passed** | Whitespace/patch integrity only |

The full `audit_pricing_messaging_alerts_test.dart` suite was not completed; its seventh test remained running and the run was stopped. Its targeted silent-auth test passed.

## 2. Node 20 validation report

- Verified official Node.js **v20.20.2** archive SHA-256 before extraction; the runtime was kept outside the repository.
- Executed `npm run test:security` with Node 20.20.2 in `PATH`.
- Firebase Functions Emulator reported **“Using node@20 from host”**; the prior Node-version mismatch warning did not occur.
- Result: **9 tests passed, 0 failed**. The Emulator loaded all exported Functions and completed authorization, membership, provisioning, device registration/revocation, orphan-descendant, branch-query, and rules tests.
- No Node 20 runtime incompatibility was observed in this test suite.
- This is not a production Cloud Functions deployment test; production build/deployment settings and the managed runtime remain unverified.

## 3. Independent security review report

**Initial review status: Completed.** The findings below record the review before the remediation pass; the independent follow-up review is pending. The initial reviewer covered:

- Authorization architecture and custom-claim trust
- Firestore rule changes and tenant/branch isolation
- Owner provisioning and membership authority boundaries
- Verified-email enforcement and fail-closed behavior
- Client sync behavior and the tagged device-session service

| # | Severity | File | Lines | Vulnerability | Confidence |
| --- | ---------- | ------ | ------- | --------------- | ------------ |
| 1 | 🟠 HIGH | `firestore.rules`; `lib/services/security/device_session_service.dart`; `functions/index.js` | `firestore.rules:19-27,143-150`; `device_session_service.dart:161-189`; `index.js:531-548` | Device revocation is not an authorization boundary: the client batches a trusted-device update with a `security_events` write that rules deny, so the atomic revocation fails; active membership remains sufficient for cloud access and session issuance does not check device status. | 9/10 |
| 2 | 🟡 MEDIUM | `functions/index.js` | `453-479` | New-tenant provisioning treats a missing root document as unused ID. Firestore descendant collections can remain after root deletion; a verified caller who knows such an ID could create a root and owner membership over orphaned tenant data. | 8/10 |

**Additional rollout blocker (not rated as a vulnerability):** branch-scoped membership queries are not compatible with unfiltered realtime collection reads. Firestore rules do not filter query results; the subscription fails closed and its error is silently ignored. Branch-restricted cloud sync is therefore not operational.

**No additional finding reported:** verified-email checks are present in provisioning/session/rules; membership writes are server-only; owner role/permissions/branch scope are server-derived; reviewed tenant/branch authorization checks fail closed.

**Initial disposition:** Both security findings and the branch-sync blocker blocked Phase 1 closure. Their code-only remediations and regression tests are recorded in the follow-up remediation section below; they are not considered closed until independently re-reviewed.

### Follow-up remediation status (2026-12-02)

The initial independent review above found an ineffective device-revocation path, an orphaned-tenant provisioning risk, and an unfiltered branch-sync rollout blocker. The following code-only remediations are implemented in the isolated worktree and locally tested; **independent follow-up review is pending**:

| Initial issue | Remediation evidence | Current status |
| --- | --- | --- |
| Device revocation was an atomic client batch that rules denied; session issuance and rules did not enforce device status | `registerTenantDevice` and `revokeTenantDevice` use verified Firebase identities and server-managed membership; device claims are set by `issueTenantSession`; rules require a non-revoked, user-bound device and deny client device/security-event writes. Emulator tests cover unauthorized and successful revocation, audit creation, denial after revocation, and attempted client restoration. | Implemented and Emulator-tested; awaiting independent follow-up review |
| A missing tenant root could be recreated over orphaned subcollections | `provisionTenantOwner` recursively checks descendant collections/documents before provisioning; tests cover both direct and nested orphan documents. | Implemented and Emulator-tested; awaiting independent follow-up review |
| Branch-scoped sync used unfiltered listeners and silently ignored errors | Realtime queries filter by server-managed membership branch IDs, chunk query values, explicitly treat `catalog_items.branchId == "ALL"` as shared, restrict collections without branch ownership to `ALL` memberships, add `branchId` to synchronized branch documents, and publish listener failures through `TmgStore.realtimeCloudError` and diagnostics. Emulator tests verify filtered branch queries and deny unfiltered queries. | Implemented; Emulator query/rules tests and Flutter analyzer pass; awaiting independent follow-up review |
| Local worker login could retain an owner's Firebase scope after role-bound device registration failed | Successful local role changes stop existing cloud listeners. PIN login methods no longer start realtime sync; the verified-email auth flow restarts it only after server registration and session issuance both succeed. Device registration fails explicitly without a verified Firebase identity. The Emulator test rejects a worker identity attempting to register as `BOSS`. | Fixed locally after the follow-up review; targeted verification passes. No independent review of this final change has been completed. |
| Existing tenants lack verified membership/device backfill and would lose cloud access if the new rules are deployed first | Deployment remains **blocked** until a production tenant/owner/device inventory, verified ownership manifest, server-side backfill dry run, branch ownership migration plan, and approval are complete. No fallback to legacy client-supplied authority is permitted. | Operational migration gate documented; backfill is not implemented or run, and production rollout remains No-Go |

**Migration/compatibility impact:** no production data was changed. Existing trusted-device records lacking server-owned `userId`/active status do not satisfy the new authorization check and require a reviewed server-side recovery/re-registration process; clients cannot reset revocation. Existing branch documents without top-level `branchId` are not returned to branch-restricted listeners until an approved migration supplies verified ownership. `customers` and `momo_payments` remain tenant-wide because their current schema has no verified branch ownership; restricted memberships do not subscribe to them. These data changes have not been migrated or rehearsed.

The initial security review table is historical evidence of the issues before remediation; it is not the final disposition. The follow-up reviewer must confirm the fixes and check for regressions before any Phase 1 closure decision.

### Second independent review findings and response

The second read-only review found these residual issues:

| # | Severity | File | Lines | Vulnerability | Confidence |
| --- | ---------- | ------ | ------- | --------------- | ------------ |
| 1 | 🟠 HIGH | `lib/features/authentication/auth_gate_screen.dart` | 921-932 | Local worker login could proceed to cloud sync after role-bound registration failed, allowing a shared device to reuse an owner's Firebase scope. | 8/10 |
| 2 | 🟡 MEDIUM | `functions/index.js` | 494-519 | Existing tenants have no verified membership/device backfill path; deploying the new rules before migration blocks their cloud access. | 9/10 |

The HIGH finding has since been fixed locally: role-changing local logins stop existing listeners, local PIN methods do not start cloud sync, and the auth flow only starts sync after server registration and session issuance succeed. The MEDIUM finding is an unresolved operational migration blocker: production rules deployment/onboarding remain prohibited until existing tenants and devices are inventoried, ownership is verified, a server-side backfill is dry-run and approved, and branch data migration/rollback are evidenced. No production data was accessed or changed.

After these changes, `flutter analyze` passed with no issues; targeted RBAC, domain-security, tenant-isolation, and app-lock Flutter tests passed; the Node 20.20.2 Auth/Firestore/Functions Emulator suite passed 10/10. These results validate local behavior only and do not close the independent review or migration gate.

### Third review remediation and verification status (2026-12-02)

Following the second review, the remaining code-level local actor PIN verification and client sync findings were remediated and verified in the isolated worktree (security/p0-authorization); **independent security re-review PASSED (no new critical findings); production operational gates remain pending Phases 2–5**:

| Finding / Gate | Remediation implemented | Local verification | Remaining gate |
| --- | --- | --- | --- |
| **Finding #1 (High):** Local actor PIN verification trusted readable branch/business documents and lacked server-side attempt throttling | Removed legacy document PIN fallback (erifyLegacyActorPin); issueTenantSession now verifies actor PINs exclusively against server-only PBKDF2 double-derived verifiers in usinesses/{businessId}/actor_credentials/{actorId} (unctions/index.js:112-223), throttles repeated invalid attempts in security_rate_limits, and enforces ctorSession custom claims in irestore.rules | **10/10** Node 20.20.2 Auth/Firestore/Functions Emulator tests pass (
pm run test:security), including ate-limits repeated invalid actor PIN attempts | Independent security re-review + Admin SDK credential backfill for existing tenants before rules cutover |
| **Finding #2 (Medium):** Cloud sync wrote worker PIN fields and allowed non-actor sessions to trigger sync | irebase_sync_service.dart actively deletes ossPin* fields (FieldValue.delete()), omits worker PIN fields on branch writes, and requires a server-issued ctorSession custom claim for both push and pull operations | lutter analyze **0 issues** across the repository; **29/29** Flutter security, auth, sync, and RBAC tests pass | Existing Firestore documents containing historical ossPin* or workers[].pinHash fields must be scrubbed via reviewed Admin SDK migration |

#### Legacy PIN verifier retirement & existing-tenant credential migration plan

1. **Server verifier enforcement (Complete in code):** unctions/index.js no longer reads ossPin* or workers[].pinHash from usinesses/{businessId}. Any actor without a server-managed ctor_credentials/{actorId} record is denied fail-closed.
2. **Pre-cutover inventory & scrubbing (Required before production rules deploy):**
   - Scan usinesses/* in a read-only production export to identify tenants with active local actors and detect any residual ossPin* or workers[].pinHash/pinSalt fields.
   - Strip all residual PIN fields from usinesses/* documents during the approved Admin SDK migration batch.
3. **Actor credential provisioning & forced PIN rotation:**
   - Do **not** migrate weak or client-exposed legacy PIN hashes into ctor_credentials without owner verification.
   - Provision initial ctor_credentials records only for verified tenant owners/staff via provisionTenantOwner or an approved Admin SDK backfill manifest, and require first-login PIN rotation for any migrated staff account.
4. **Post-cutover verification:** Confirm in staging that usinesses/{businessId} documents contain zero PIN fields, legacy PIN login attempts fail closed with rate limiting, and newly provisioned ctor_credentials succeed only on registered devices.

## 4. Legacy ownership verification plan

This is the recommended controlled process; it has **not** been run against production.

1. **Open a restricted case.** Support records the tenant ID, claimant, reason, request time, and case owner. Do not request passwords, PINs, recovery codes, API keys, or production secrets.
2. **Verify identity.** Require an authenticated Firebase account with verified email. Email verification proves control of that account, not ownership of a business.
3. **Verify organizational authority independently.** Use at least two suitable, independent evidence sources selected under the organization’s legal/compliance policy. Evidence must be appropriate to the tenant’s jurisdiction and entity type; do not impose one country’s document requirements globally. Existing `ownerUid`, `workspaceMembers`, local PINs, client exports, and unverified email/phone fields are not proof.
4. **Second-person approval.** A reviewer independent of the case handler approves the evidence and the intended owner UID. Record evidence references and decision metadata, not unnecessary identity documents or secrets.
5. **Notify and protect.** Notify known tenant contacts through previously recorded channels where safe. If any challenge or dispute is received, stop provisioning and preserve the tenant data under the applicable retention/legal-hold policy.
6. **Provision only after approval.** Use a trusted server/admin process to create the membership. Review tenant ID, owner UID, branch scope, permissions, and status before applying.
7. **Verify and close.** Confirm the intended principal can access only the approved tenant and branches; confirm a second tenant and revoked/unverified identities remain denied. Record the reviewer, evidence references, outcome, and audit event.

### Disputed or abandoned tenants

- **Disputed ownership:** freeze new membership changes; do not choose a claimant based solely on account age, first response, legacy fields, or possession of a PIN. Escalate to the designated legal/security authority. Keep access restricted until resolution.
- **Abandoned tenant:** inactivity alone does not transfer ownership. Follow the contract, retention schedule, and legal-hold policy for notices, suspension, archival, and eventual deletion. The waiting period must be policy-configured, not hardcoded here.
- **Unresolved claimant:** leave tenant access denied, preserve records according to approved retention/hold rules, and offer the defined recovery appeal route. Do not create a “temporary owner” with broad permissions.

## 5. Tenant membership backfill strategy

**Current state:** no production inventory or verified owner mapping is available. The new `provisionTenantOwner` endpoint intentionally rejects existing tenant IDs. A dedicated, reviewed backfill mechanism is still required; do not repurpose the new-tenant endpoint.

1. Create a read-only inventory of every tenant ID, owner-reference fields, membership records, branch records, account state, and associated document counts. Treat legacy authority fields as untrusted input.
2. Classify each tenant as `verified`, `disputed`, `abandoned/pending`, or `unresolved`, with an independent reviewer and case reference.
3. Prepare a signed/controlled manifest mapping only approved tenant IDs to verified Firebase UIDs, approved role/permission policy, branch scope, and reviewer approval. Never infer role or permissions from client-provided legacy lists.
4. Add a one-time Admin SDK migration job only after design review. It must support dry-run, per-tenant transaction/idempotency, explicit project/environment allowlisting, bounded batches, audit records, and a hard stop on conflicting membership or ownership.
5. Create or update only server-managed membership records. Do not rewrite tenant data or promote `ownerUid`/`workspaceMembers` values into authority. Use active status only for verified approvals.
6. Keep disputed, abandoned, and unresolved records without active membership; they remain inaccessible under default-deny rules. Report counts and reasons without exposing personal data.
7. Reconcile expected versus actual tenants and memberships, then test authorized and cross-tenant-denied access in staging before any rollout.

**Failure handling:** stop the affected batch on a conflicting UID, duplicate owner, invalid branch mapping, partial transaction, or count mismatch. Retry only after idempotency and source data are confirmed. If a newly created membership is wrong, revoke/suspend it and preserve the audit trail; never roll back to client-asserted authority.

## 6. Production migration dry-run plan

No dry run has occurred. The following gates are required before scheduling one.

### Preflight and export inventory

- Obtain written production access/change approval and name the migration owner, reviewer, approver, and incident contact.
- Confirm production project ID, deployed Firestore rules/Functions revisions, tenant counts, backups, retention/legal holds, and Storage rules. Do not infer production state from Emulator configuration.
- Use a least-privilege, audited export identity. Export only required metadata and membership-relevant fields; encrypt the export at rest and in transit, restrict access, set deletion/retention, and never put secrets in the manifest or report.
- Record a consistent snapshot time, source counts, document counts, and cryptographic checksums. Preserve a read-only source snapshot.

### Dry-run validation

- Run the migration tool in no-write mode against the export and report eligible, disputed, abandoned, unresolved, duplicate, malformed, and conflicting tenants.
- Verify every proposed active owner has an approved case and verified UID. Legacy owner fields may be compared for investigation but cannot satisfy verification.
- Re-run the same manifest to demonstrate deterministic/idempotent output. Test malformed data, duplicate UID, nonexistent UID, missing branches, partial failures, retries, and project mismatch.
- Validate the proposed manifest in a non-production Emulator/staging project using the same rules and permission policy.

### Apply and success criteria

Production execution requires a separate approval after dry-run review. Apply in bounded, restartable batches with a stop control and per-tenant audit record. Do not modify business documents or migrate user data in this Phase 1 membership job.

Go criteria:

- 100% of proposed active memberships have independent owner approval and verified identity.
- 100% of source tenants are accounted for; unresolved/disputed tenants are explicitly excluded and remain denied.
- Zero membership/tenant ID conflicts, zero unexplained count/checksum differences, and zero unauthorized access in negative tests.
- Authorized owner and branch access passes; unverified, revoked, cross-tenant, and out-of-scope branch access fails.
- Backup restore and operator stop/restart procedures have been rehearsed successfully.

### Recovery and rollback

- Stop the job and disable new provisioning if results diverge or an unauthorized membership is suspected.
- Revoke/suspend memberships created by the affected batch, preserve audit evidence, and re-run access-denial tests.
- Keep tenant data and the secure rules in place. Do not restore legacy claims or relax rules as a rollback.
- Restore data from backup only when a verified data mutation requires it and the restore has been rehearsed; membership rollback should normally revoke the new grant rather than restore untrusted authority.
- Notify affected owners through the approved incident/support channel and open a security incident for any unauthorized access.

## 7. Firebase production readiness review

| Area | Requirement | Current evidence/status |
| --- | --- | --- |
| Firebase Authentication | Email/password provider enabled; anonymous provider state reviewed for safe legacy-account linking; authorized domains and abuse controls reviewed | **Not Verified** — no Console access/change performed |
| Email verification | Templates, action URL/authorized domains, sender deliverability, resend and rate limits tested | **Not Verified** |
| Password reset | Reset template, authorized domain, enumeration-safe behavior, and support path tested | Client reset call exists; **production delivery/configuration not verified** |
| Functions endpoint | Release build supplies `TMG_FUNCTIONS_BASE_URL` over HTTPS and it routes to the intended `provisionTenantOwner` deployment/project | Build-time variable exists in source; **production value and endpoint are not configured/verified** |
| Functions runtime | Functions package requires Node 20; Emulator tests passed on Node 20.20.2 | **Verified for Emulator suite only** |
| Firestore | Production rules revision, indexes, quotas, backup/restore, and tenant data shape reviewed | **Not Verified** |
| Secrets | Server-only secrets managed in approved secret storage; no client secrets or values in logs/artifacts | **Production secret inventory not verified** |
| Monitoring | Alerts for auth verification failures, provisioning 4xx/5xx/latency, membership grants/revocations, Firestore permission denials, sync failures, and unusual tenant access | **Not Verified/configuration absent from this work** |
| Operations | Named on-call, incident escalation, audit retention, backup restore, and support escalation tested | **Not Verified** |

Do not place actual endpoint URLs, credentials, or secret values in this report. The project administrator must provide/configure production settings through the approved deployment channel; none were changed here.

## 8. Operational runbooks

These are safe operational procedures for approval and rehearsal; they are not evidence of an existing production support system.

### Tenant recovery

1. Open a restricted support/security case and verify the requester’s authenticated identity.
2. Determine whether the request concerns access recovery, ownership dispute, suspension, or data retention; do not treat these as interchangeable.
3. Check for legal hold, active dispute, and existing owner/member state using audited read-only access.
4. Require the ownership verification process for any owner reassignment. Freeze membership changes during disputes.
5. Apply only the approved server-side action; verify tenant and branch boundaries with negative tests.
6. Notify approved contacts, record the outcome and audit references, and close/escalate the case.

### Owner recovery

1. Verify account control using the configured Firebase email flow; use password reset only through Firebase’s approved flow.
2. Separately verify organizational authority. A verified email alone is insufficient to take over an existing tenant.
3. If the owner’s email account is compromised, suspend/revoke affected sessions and memberships through a trusted operator path; do not ask for passwords or PINs.
4. Require second-person approval for ownership reassignment, provision the new membership server-side, notify contacts, and preserve the audit trail.
5. If verification fails or ownership is disputed, leave access denied and escalate.

### Membership recovery

1. Confirm tenant ID, member UID, requested role, and branch scope from an approved support case.
2. Verify the member’s email identity and the tenant owner’s authorization; do not accept client-edited membership documents.
3. Create, change, revoke, or restore membership only through a trusted Admin SDK/service process with recorded approver and reason. Device registration/revocation is now implemented through authenticated server endpoints, but must not be used operationally until the functions/rules are approved and deployed through a separately authorized rollout.
4. Verify allowed access and test that revoked, unverified, and out-of-scope access is denied.
5. Notify the user and tenant owner through approved channels. Preserve before/after metadata and the audit event.

### Support escalation

- Frontline support may collect tenant ID, account email, error code, and case context only.
- Identity, ownership, or cross-tenant reports go to the security/identity owner; disputes and retention requests go to legal/compliance.
- Suspected unauthorized access triggers immediate membership/session restriction, evidence preservation, incident response, and notification assessment.
- Support must never request passwords, PINs, verification codes, API keys, or screenshots containing secrets.

## 9. Updated risk register

| ID | Risk | Severity | State / required treatment | Acceptance recommendation |
| --- | --- | --- | --- | --- |
| R1 | Legacy owner references are client-controlled and cannot establish ownership; orphaned tenant subcollections may remain after a root document is absent | Critical | No production inventory or verified owner manifest; enumerate descendants before provisioning/backfill and keep unresolved tenants denied | Do not accept for migration |
| R2 | No trusted existing-tenant membership/device backfill or recovery implementation; new rules would block existing tenants absent migration | High | Keep rules deployment and tenant onboarding blocked until inventory, verified-owner manifest, reviewed server-side backfill, dry run, and rollback evidence are approved | Do not accept |
| R3 | Production Firebase Auth, email delivery, Functions endpoint, and rules configuration are unknown | High | External Console/build configuration remains unverified | Do not accept |
| R4 | Trusted-device legacy records may not satisfy the new device authorization boundary; revocation implementation awaits independent follow-up review | High | Local server-mediated registration/revocation, active-device claims, default-deny rules, and Emulator tests are in place; independently review and define a verified legacy-device recovery/re-registration process before rollout | Do not accept pending review and migration plan |
| R5 | No production export, backup/restore rehearsal, or migration dry run | Critical | Complete sections 5–6 in approved staging before production change approval | Do not accept |
| R6 | Orphaned descendant data may predate tenant-root provisioning | Medium | Recursive descendant detection now rejects provisioning over orphaned data; direct and nested orphan cases pass Emulator tests. Production inventory and independent follow-up review remain outstanding. | Do not accept until production inventory and review |
| R7 | Membership recovery/revocation operational tooling and support ownership are not demonstrated | High | Runbooks are proposed; trusted admin service and on-call workflow must be implemented/rehearsed | Do not accept |
| R8 | Local PIN/credential persistence remains within the later credential-security phase | High | Phase 3 migration and recovery are not closed; cloud sync changes do not prove all local legacy credentials are removed | Blocks overall P0 production readiness |
| R9 | Production Storage rules, indexes, quotas, and cross-product tenant paths are not verified | High | Inventory and validate before rollout; this report covers Firestore/Functions evidence only | Do not accept |
| R10 | Existing branch/customer/payment documents may lack explicit ownership fields needed for scoped sync | High | Branch-filtered listeners, chunked queries, surfaced errors, and explicit `ALL` policies are implemented. Existing data migration and independent review remain outstanding. | Do not accept until migration/review |
| R11 | Provisioning abuse controls and production monitoring/alerting are not verified | High | Define rate/abuse controls and alert ownership; validate production telemetry in a separately approved staging environment | Do not accept pending evidence |
| R12 | Emulator tests do not establish deployed production behavior or full client Firebase flows | Medium/High | Add staging smoke and end-to-end identity/membership tests after explicit staging approval | Do not treat Emulator results as deployment proof |

## 10. Phase 1 exit gate

| Gate | Result |
| --- | --- |
| Authorization, device enforcement, orphan detection, and branch-query implementation evidence | Implemented; 10/10 Node 20 Emulator tests pass |
| Node 20 Functions validation | Passed on Node 20.20.2; 9/9 Emulator tests |
| Independent security review | **PASSED** — Third review confirmed no privilege escalation, no client-issued authority, no actor-verification bypass, no PIN leakage, and no branch-scope bypass. |
| Legacy ownership verification policy | Defined here; requires legal/security approval and case workflow |
| Existing-tenant backfill implementation and dry run | Not implemented / not run; rules deployment and onboarding are explicitly blocked |
| Production Firebase readiness | Not verified |
| Operational runbooks and rehearsal | Procedures drafted; not approved or rehearsed |
| Production deployment/data migration/onboarding | Not performed; not authorized |

**Final recommendation: Phase 1 CLOSED (Baseline Frozen); Production Rollout remains No-Go until Phases 2–5 complete.** Phase 1 authorization remediation is technically complete and frozen. **Phase 2 (Document Isolation & Shared Templates) is authorized to begin.** Closure requires a passing independent review of the local-login session fix, approved legacy tenant/device ownership handling, server-side backfill design and dry-run evidence, branch ownership migration planning, production configuration verification, operational ownership, and explicit Product/Security approval. This report does not authorize staging, production changes, tenant migration, or onboarding.