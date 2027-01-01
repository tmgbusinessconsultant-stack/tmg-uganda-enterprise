# TMG Build Roadmap

This sequence is dependency-first. A phase exits only when its included screens pass the definition of done; no screen is “done” solely because it builds or looks complete on one desktop viewport.

## Global screen definition of done

Every page, sheet and modal must pass: 375 px mobile, 768 px tablet and 1440 px desktop; all first-load/loading, empty, no-results, error/retry, offline/stale, permission-denied and success states that apply; Arabic RTL and supported locale strings; 200% text scale; keyboard/screen-reader/48 px touch target audit; tenant/branch/role authorization; money/date/time-zone correctness; audit/idempotency for financial writes; tests green; `flutter analyze` clean; route/back/deep-link checks. Record any intentionally inapplicable state with rationale.

## Phase 0 — Product foundations and shell

**Screens/components:** one theme/breakpoint contract, app bootstrap and session hydration, route map, role/capability navigation, desktop sidebar, tablet rail, mobile bottom nav, context switchers, breadcrumbs, search/command palette, notification/sync/profile menus, shared state and error components.

**Exit criteria:** no split-brain theme or breakpoint behavior; routes refresh/deep-link; role/tenant/branch switching is safe; permissions are enforced server-side; shell fits test matrix.  
**Tests:** route/access matrix per actor, direct-link unauthenticated/unauthorized, browser history and native back, shell breakpoints/text scaling, Arabic, focus/keyboard, cached status.  
**Definition of done:** all shell items meet global definition; no module gets added to navigation by role-label string alone.

## Phase 1 — Landing, identity and activation

**Screens:** unified landing, market gate, auth/login, app lock, email identity/verification, recovery, first-run workspace wizard, role/branch setup, business identity/KYC entry.

**Exit criteria:** a new owner can create, verify, configure a tenant and branch, invite a staff member and reach an accurate role home; return users can recover safely. Offline entry is explicit and reconciles without duplicating accounts.  
**Tests:** registration/login/recovery state graphs, expired verification, network loss at each step, PIN brute-force/lockout and storage, session/device revocation, market/language choice, KYC states and access.  
**Definition of done:** no claim of verified identity until verified evidence exists; preserve draft safely; privacy/consent is explicit.

## Phase 2 — Owner dashboard and safe navigation to work

**Screens:** owner dashboard, CEO cockpit, role-tailored landing, business/branch context, dashboard filters, action queue, report drill-down entry.

**Exit criteria:** every KPI has freshness, definition and data drill-down; role shows only relevant actions; no business/branch ambiguity.  
**Tests:** empty/new tenant, stale data, partial failures, cross-branch totals, filtered drilldown, screen reader chart summary and performance trace with representative data.  
**Definition of done:** dashboard answers a defined operator question, not a product feature catalog.

## Phase 3 — POS and financial truth

**Screens:** worker terminal, cart, checkout/tender, receipt, held orders, cash shift, refunds/returns, payment verification state, reconciliation and manager approval.

**Exit criteria:** pending/failed/verified/settled/refunded transitions are server-truthful; duplicate retries cannot double charge, refund or post; offline policy is documented per tender.  
**Tests:** numeric/money rounding and mixed currencies, offline and reconnect, idempotency, split tender, partial/full refunds, permissions, shift close, receipt render/print and ledger posting reconciliation.  
**Definition of done:** no irreversible financial action without explicit confirmation/authority and audit evidence.

## Phase 4 — Catalog, stock and purchasing

**Screens:** catalog, item detail/edit, scan, stocktake, stock transfer, receiving, purchase order, supplier workspace/order tracking.

**Exit criteria:** one stock-movement ledger, branch scope explicit, product search/pagination scales, offline counts have conflict review.  
**Tests:** concurrent count/receive/sale, duplicate scan, negative stock policy, multi-branch transfer lifecycle, permissions, CSV import/export and large inventory paging.

## Phase 5 — Customer, marketplace and partner network

**Screens:** customer records/CRM, order history, marketplace browse/listings/RFQ, vendor onboarding/KYC, partner hub/job posting, delivery fleet, partner wallet/payout/dispute, supplier/customer external portals.

**Exit criteria:** distinct buyer, seller, supplier, delivery and customer roles; KYC and payout status auditable; data isolation verified; customers have a true self-service route rather than internal admin reuse.  
**Tests:** listing publication, RFQ/quote transitions, fraud/duplicate submissions, delivery status, disputes, PII consent, identity revocation, payout idempotency and cross-tenant non-disclosure.

## Phase 6 — Vertical workflows

**Screens:** retail/hardware, service, restaurant, pharmacy, school, water, SACCO, rentals, fuel, agriculture, logistics and custom-industry workspaces.

**Exit criteria:** each enabled `BusinessType` has domain model, workflow/statuses, role permissions, data validation, correct local tax/currency/units and industry-specific report; unsupported sectors stay explicitly unavailable.  
**Tests:** one end-to-end domain workflow per sector plus money/unit/expiry/ledger/privacy/regulatory edge cases; all widget screens match the central template families.

## Phase 7 — Finance, workforce, reporting and governance

**Screens:** ledger/accounting, payout/reconciliation, payroll/workforce, audit history, roles/delegation, approvals, retention/legal hold, reporting/forecasting, scheduled digests, branch command center.

**Exit criteria:** financial statements reconcile to source events; audit log writes are server-trusted/append-only; least privilege and separation-of-duties tests pass; report exports are scoped.  
**Tests:** double-entry invariants, reversal and period-close, permission escalation, immutable audit, timezone/day-boundary, report filters/pagination, retention access and export redaction.

## Phase 8 — AI, documents, integrations and platform administration

**Screens:** AI center/copilot, document vault/editor/review, marketing/media studio, developer/API/webhook portal, SSO, subscription/billing, release packaging, device intelligence, platform admin.

**Exit criteria:** AI tools show source/evidence and approval boundaries; no silent provider switch; integrations use scoped credentials and visible health; platform admin data plane cannot be reached through tenant navigation.  
**Tests:** prompt/data isolation, tool authorization, malformed provider payloads, network fallback, document access/version/audit, webhook signature and replay protection, plan entitlement, SSO claims and platform-admin privilege boundary.

## Phase 9 — Release readiness / customer proof

**Screens:** all named inventory surfaces, operational help/support and release notices.

**Exit criteria:** full test suite/analyzer on CI; release bundle/performance budgets; backup restore drill; payment reconciliation; accessibility/RTL review; production Firestore rules test; support runbook and observability dashboards; staged rollout and rollback procedure.  
**Tests:** prelaunch suite, device/browser matrix, load/chaos tests at production-like data scale, PII scan, FCM permission/receipt, crash-free startup and offline recovery.

## Priority gates

- **P0:** none assigned by this static audit without a reproduced release-blocker.
- **P1:** payment/ledger correctness, tenant authorization proof, offline consistency, money representation, auth/RBAC convergence, Luganda locale bug, screen accessibility/state certification.
- **P2:** role-complete workforce/KYC/CRM surfaces, advanced reports, onboarding help, multi-branch and sector parity.
- **P3:** cosmetic polish and lower-risk motion/visual refinements.

## Risk controls / ownership

1. Each phase has a product owner, domain engineer, design reviewer and QA/security owner; financial/identity phases require independent reviewer approval.
2. Retain all audit logs, migrations and old app compatibility paths; no data migration is merged without before/after fixtures and restore test.
3. Track work by screen ID from [01_SCREEN_INVENTORY.md](./01_SCREEN_INVENTORY.md) and acceptance spec in [04_SCREEN_BY_SCREEN_BUILD_PLAN.md](./04_SCREEN_BY_SCREEN_BUILD_PLAN.md).
4. A changed capability must update route visibility, server permission, audit event, localization, tests and docs together.
