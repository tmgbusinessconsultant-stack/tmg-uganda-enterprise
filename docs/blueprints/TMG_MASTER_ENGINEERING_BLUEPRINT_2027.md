# TMG ENTERPRISE: MASTER ENGINEERING & GLOBAL PLATFORM MODERNIZATION BLUEPRINT

**Architecture Baseline Date:** January 1, 2027  
**Branch:** `feat/enterprise-modernization`  
**Verified Engineering Checkpoints:**
* `0474c48` — Global Capability Registry, dependency diagnostics, offline lease trust, `CapabilityTrustedEvidenceProvider`, `CapabilityNavigationGate` (`80/80` tests green)
* `83fe088` — Audit 04 P0/P1 sector model tenant isolation (`biz_001` eliminated) & ISO-4217 currency validation (`13/13` tests green)
* `23343d8` — Cross-module end-to-end integration verification & `CapabilityVerificationRecord` evidence (`85/85` tests green)

---

## 1. Executive Architecture Decision & ADRs

TMG Enterprise is a **single, connected global Business Operating System (BOS)** spanning **8 universal pillars** and **13 international business sectors**. We preserve TMG's existing financial, accounting, subscription, marketplace, procurement, governance, and F1–F13 UI infrastructure while closing every P0/P1 security, durability, and synchronization gap before activating real-money Enterprise Accounts.

* **ADR-001 (One Financial Truth):** Do not introduce a second independent authoritative ledger. Upgrade and harden `EnterpriseAccountingEngine` and unify `DomainEvent` posting behind one durable, idempotent financial posting contract.
* **ADR-002 (One Subscription Activation Authority):** Consolidate all payment webhooks (Stripe, PayPal, Flutterwave, Pesapal, Mobile Money) and Super Admin verification (`render-backend/server.js`) into one authoritative subscription activation pipeline. Eliminate client-side paid entitlement grants (`applyLocalPlanActivation`).
* **ADR-003 (Zero Client-Side Balance/Settlement Authority):** Client-side balances, local Hive caches, and caller-supplied booleans (`paymentVerified = true`, `signatureValid = true`) never grant paid entitlements or confirm real-money settlement.
* **ADR-004 (Unified F1–F13 Experience):** Do not build 36 disconnected financial screens. Embed the Enterprise Account, Payments, Treasury, Settlements, and Reconciliation workflows into the existing 8 BOS pillars and reusable F1–F13 screen families.
* **ADR-005 (Regulatory & Custody Gate):** Never launch real-money custody, payouts, cards, or cross-border transfers in any country until its legal operating model (Partner, Licensed, Bank-Direct, or Cash/Offline) is written, approved, and encoded in its `CountryPack`.

---

## 2. Consolidated Audit Evidence Register (Audits 01 through 09)

| Audit | Scope | Key Discoveries & Open Findings |
| :--- | :--- | :--- |
| **Audit 01** | Financial Infrastructure Inventory | Discovered reusable engines: `EnterpriseAccountingEngine`, `FinancialReconciliationService`, `PaymentProvider`, `PaymentVerificationService`, `SubscriptionPaymentService`, `SubscriptionBillingCenterEngine`, `PartnerPaymentGatewayService`, `ProcurementEngine`, `CurrencyService`, `JurisdictionTaxEngine`. |
| **Audit 02–02F** | Ledger Integrity, Persistence & Recovery | `P0-005`/`P0-006`: `EnterpriseAccountingEngine` inserts journals into `_entries` before `_persist()` and silently swallows storage errors (`catch (e)`). `P0-007`/`P0-008`: `tmg_store.dart` truncates `allDomainEvents` at 500 items and marks all tenant events `syncedToCloud: true` whenever `flushed > 0`. `P0-015`: `enterprise_accounting_ledger_card.dart` exposes sample GL posting & hardcoded `'FY2026'` closing without execution-boundary RBAC. |
| **Audit 03–03E** | Payment Providers, Backend Authority & Webhooks | `P0-001`/`P0-002`/`P0-003`: `render-backend/server.js` has two activation paths (`activateVerifiedSubscription` at lines 36–57 vs `createAdminPaymentVerifyHandler` at lines 979–1218); webhook path bypasses server pricing validation, defaults unknown plans to `'Business'`, and references undefined `firestoreDb` at line 53. `P0-004`: `subscription_upgrade_dialog.dart` calls `applyLocalPlanActivation`. |
| **Audit 04–04B** | Subscription Billing, Invoices & Entitlements | `P0-014`: `SubscriptionBillingCenterEngine.createDocument` creates receipts without verified provider settlement proof and suppresses persistence errors. Field mismatch between `SubscriptionPaymentService` (`amount`/`currency`) and `SubscriptionBillingCenterEngine` (`displayAmount`/`displayCurrency`). Tax rate inferred from currency code instead of jurisdiction. |
| **Audit 05–05B** | Marketplace, Procurement & Partner Payouts | `P0-009`/`P0-010`: `CustomerMarketplaceService.checkout` defaults `paymentVerified = true` and deducts stock before durable order persistence. `P0-011`/`P0-012`/`P0-013`: `tmg_store.dart` allows `executeAutomatedPartnerPayout` from `pending` status, defaults `approvedBy` to `'TMG Admin'`, and marks payouts `paid` from manual reference strings. |
| **Audit 06** | Country Packs, Currency Precision & Tax | `CountryProfile`, `MarketConfig`, `CurrencyService`, `CurrencyNeutralAdapter`, and `JurisdictionTaxEngine` exist, but monetary precision assumes 2 decimal places (`* 100`) instead of ISO-4217 minor-unit metadata (`0`, `2`, `3` decimals) and country selection is coupled to locale/currency. |
| **Audit 07** | Financial Authorization & Fraud Controls | `CapabilityActorTrustPolicy`, `EnterpriseRbacEngine`, and `TmgWorkspaceAuthorizationService` exist, but payout destination ownership verification, maker-checker separation, transaction velocity limits, and verified actor UID attribution on GL journals require enforcement. |
| **Audit 08 & 09** | Navigation, Screens & Duplicate Workflows | `CapabilityNavigationGate` enforces route registration (`capability_navigation_gate.dart:39`), while `BosGovernanceGuard.pillarForRoute` still has a legacy fallback (`bos_architecture.dart:493`). Dedicated sector workspaces (`PharmacyWorkspaceScreen`, `RestaurantWorkspaceScreen`, `SchoolWorkspaceScreen`) overlap with `IndustryModulesScreen`, which also requires strict patient consent and privacy minimization on WhatsApp notices. |

---

## 3. Master P0 Release-Blocking Backlog (`P0-001` to `P0-015`)

| ID | Priority | Component & Exact Location | Required Engineering Fix |
| :--- | :--- | :--- | :--- |
| **P0-001** | **P0** | `render-backend/server.js:36–57, 979–1218` | Unify webhook activation and admin payment verification behind one authoritative server activation service. |
| **P0-002** | **P0** | `render-backend/server.js:36–57, 94–108, 525–535` | Enforce Stripe timestamp tolerance, server-side payment-intent lookup, exact amount/currency match, and tenant ownership before activation. |
| **P0-003** | **P0** | `render-backend/server.js:53` | Fix undefined `firestoreDb` reference (`db`) and cover with automated backend transaction tests. |
| **P0-004** | **P0** | `lib/features/platform_v2/services/subscription_payment_service.dart:315–328` & `subscription_upgrade_dialog.dart:318,407,483` | Separate `locallyDisplayedPlan` from server-signed `WorkspaceEntitlementDecision`; `applyLocalPlanActivation` must never unlock paid capabilities without a valid RSA-signed license. |
| **P0-005** | **P0** | `lib/services/accounting/enterprise_accounting_engine.dart:298–309` | Stop swallowing Hive/durable storage exceptions in `_persist()`; return explicit `FinancialPostingResult` (`committed`, `persistenceFailed`, `rejected`). |
| **P0-006** | **P0** | `lib/services/accounting/enterprise_accounting_engine.dart:352–362` | Commit durable storage **before** inserting into in-memory `_entries` and implement `hydrateFromDisk()` with balance & tenant verification. |
| **P0-007** | **P0** | `lib/services/offline/tmg_store.dart:10358–10386` & `firebase_sync_service.dart:600–660` | Return `DomainEventSyncResult` (`acknowledgedEventIds`, `rejectedEventReasons`) and mark only explicitly acknowledged events `syncedToCloud: true`. |
| **P0-008** | **P0** | `lib/services/offline/tmg_store.dart:2328–2329` | Never drop unsynchronized financial events when pruning `allDomainEvents` above 500 entries; archive or retain all `!syncedToCloud` events durably. |
| **P0-009** | **P0** | `lib/services/marketplace/customer_marketplace_service.dart:294–305, 389–418` | Change checkout default to `paymentVerified = false` and bind order confirmation strictly to server/provider-verified payment records. |
| **P0-010** | **P0** | `lib/services/marketplace/customer_marketplace_service.dart:380–425` | Coordinate stock reservation, durable order persistence, and rollback/compensation on failure. |
| **P0-011** | **P0** | `lib/services/offline/tmg_store.dart:12772–12774` | Enforce approved-only payout execution (`req.status == PartnerWithdrawalStatus.approved`); reject `pending` requests. |
| **P0-012** | **P0** | `lib/services/offline/tmg_store.dart:12726–12749` | Require verified `TmgUserContext` with platform-admin/payout-approver permission; remove `'TMG Admin'` fallback string. |
| **P0-013** | **P0** | `lib/services/offline/tmg_store.dart:12826–12850` & `partner_payment_gateway_service.dart:150–160` | Distinguish `submitted` from `settled`; require provider settlement confirmation before marking payouts `paid`. |
| **P0-014** | **P0** | `lib/features/platform_v2/services/subscription_billing_center_engine.dart:240–309` | Require verified payment reference for `BillingDocumentType.receipt`, align `amount`/`currency` fields with `SubscriptionPaymentService`, and fail closed if persistence fails. |
| **P0-015** | **P0** | `lib/features/dashboard/widgets/enterprise_accounting_ledger_card.dart:257–302` | Gate sample GL posting to isolated demo mode and require verified `finance.write` / fiscal-close authorization + explicit period selection for `closeFiscalPeriod`. |

---

## 4. Target 7-Layer System Architecture & Enterprise Account Model

1. **Layer 1 — Identity & Governance:** `ActorContext` (`actorUid`, `tenantId`, `businessId`, `branchId`, `authenticatedSessionId`, `permissions`, `authenticationAssurance`, `authorizationDecisionId`) resolved server-side (NIST SP 800-63 Rev 4 / OWASP ASVS 5.0).
2. **Layer 2 — Capability Architecture:** `TmgCapabilityRegistry`, `CapabilityDependencyPolicy`, `CapabilityTrustedEvidenceProvider`, `CapabilityNavigationGate`.
3. **Layer 3 — Business Domains:** POS, Inventory, Procurement, Marketplace, Delivery, Payroll, CRM, Assets, Documents, Subscription Billing.
4. **Layer 4 — Authoritative Financial Core:**
   * **EnterpriseAccount** (business container: `accountId`, `tenantId`, `legalOwnerId`, `accountType`, `currencyCode`, `countryCode`, `status`, `custodyModel`, `providerAccountReference`, `restrictions`).
   * **LedgerAccount & FinancialJournal** (double-entry balanced postings using ISO-4217 integer minor units `amountMinor`, `IdempotencyRecord`, `FinancialReservation`, `FinancialReversal`, `FinancialOutboxEvent`).
   * **8 Ledger-Backed Money States (Never Editable Balances):** `pending`, `available`, `reserved`, `withdrawable`, `disputed`, `platformPayable`, `cashCollected`, `reconciliationException`.
5. **Layer 5 — Payment Orchestration:** Canonical 11-state lifecycle (`CREATED` → `AWAITING_CUSTOMER` → `PROCESSING` → `AUTHORIZED` → `CAPTURED` → `SETTLEMENT_PENDING` → `SETTLED` / `FAILED` / `CANCELLED` / `REFUNDED` / `DISPUTED`) via `PaymentProviderAdapter`.
6. **Layer 6 — Global Country Pack:** `CountryPack` (`countryCode`, `supportedCurrencies`, ISO-4217 `currencyMetadata`, `taxPolicy`, `invoicePolicy`, `paymentProviderEligibility`, `payoutRailEligibility`, `bankAccountValidation`, `payrollRules`, `privacyRules`, `dataResidencyPolicy`, `regulatoryApprovalStatus`).
7. **Layer 7 — Experience Architecture (F1–F13):** Consolidated into the existing 8 BOS pillars (`Account Overview & Details`, `Payments & Approvals`, `Transactions & Statements`, `Treasury, Settlements & Reconciliation`, `Marketplace & Delivery Finance`, `Payroll & Supplier Batches`, `Financial Governance & Country Config`) using WCAG 2.2 AA components (`MoneyAmountDisplay`, `BalanceStateCard`, `TransactionStatusBadge`, `ApprovalQueueTable`, `ReconciliationExceptionPanel`, `VerifiedPayoutDestinationCard`).

---

## 5. Phased Implementation Flow & Production Release Gates (`Gates A–J`)

| Phase | Workstream | Key Deliverables & Exit Criteria |
| :--- | :--- | :--- |
| **Phase 0** | Architecture Baseline & Safety Gates | Master Blueprint committed (`docs/blueprints/`), untracked audit reports preserved, baseline test suite green. |
| **Phase 1** | Payment Authority Hardening (`P0-001`–`P0-004`, `P0-014`) | Unified backend subscription activation (`server.js`), `firestoreDb` fix, Stripe timestamp & amount/currency verification, client local activation decoupled from signed license entitlement, verified receipt issuance. |
| **Phase 2** | Ledger Durability & Event Recovery (`P0-005`–`P0-008`, `P0-015`) | Durable `FinancialPostingResult`, `EnterpriseAccountingEngine.hydrateFromDisk()`, idempotency keys, exact `DomainEventSyncResult` acknowledgments, unsynced outbox retention protection, accounting card RBAC & demo isolation. |
| **Phase 3** | Financial Authorization & Payout Security (`P0-011`–`P0-013`) | Approved-only payout execution, verified `TmgUserContext` approval, maker-checker & payout destination ownership checks, provider settlement confirmation before `paid`. |
| **Phase 4** | Marketplace & Workflow Consistency (`P0-009`–`P0-010`) | `paymentVerified = false` default on marketplace checkout, stock reservation & failure compensation, procurement/CRM/asset coordinated state transitions. |
| **Phase 5** | Canonical Money & Country Pack Contracts | ISO-4217 0/2/3 minor-unit precision, versioned FX rates, jurisdiction-aware tax engine, `CountryPack` registry with regulatory approval status. |
| **Phase 6** | Enterprise Account Financial Core | `EnterpriseAccount` registry, 8-state ledger-backed balance projections, reservation & reversal engine, daily reconciliation engine. |
| **Phase 7** | Cross-Module Financial Integration | End-to-end POS, Marketplace split, Procurement, Payroll batch, Delivery/COD, and Subscription ledger postings. |
| **Phase 8** | F1–F13 Financial Experience & Sector Consolidation | Reusable financial UI components, canonical sector workspaces (`PharmacyWorkspaceScreen`, `RestaurantWorkspaceScreen`, `SchoolWorkspaceScreen`), WhatsApp consent & PHI minimization. |
| **Phase 9** | Provider & Country Certification | Live sandbox/certification verification per country pack and payment/bank adapter. |
| **Phase 10** | Production Release Certification | All **10 Release Gates (Gates A–J)** verified: Authorization, Durability, Idempotency, Tenant Isolation, Payment Authenticity, Payout Safety, Accounting Invariants, Reconciliation, Failure Recovery, Regulatory Readiness. |
