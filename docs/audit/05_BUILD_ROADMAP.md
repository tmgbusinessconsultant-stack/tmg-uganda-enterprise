# TMG Build Roadmap

**Build-session documentation rule:** Every future build session must append its date, phase, changes, tests and unverified items to [CHANGELOG.md](./CHANGELOG.md), and update [00_TMG_WORLD_CLASS_AUDIT.md](./00_TMG_WORLD_CLASS_AUDIT.md) plus this roadmap before finishing. Preserve earlier audit findings as history; add dated status rather than silently rewriting them.

This sequence is dependency-first. A phase exits only when its included screens pass the definition of done; no screen is “done” solely because it builds or looks complete on one desktop viewport.

## Global screen definition of done

Every page, sheet and modal must pass: 375 px mobile, 768 px tablet and 1440 px desktop; all first-load/loading, empty, no-results, error/retry, offline/stale, permission-denied and success states that apply; Arabic RTL and supported locale strings; 200% text scale; keyboard/screen-reader/48 px touch target audit; tenant/branch/role authorization; money/date/time-zone correctness; audit/idempotency for financial writes; tests green; `flutter analyze` clean; route/back/deep-link checks. Record any intentionally inapplicable state with rationale.

## Phase 0 — Product foundations and shell

**Screens/components:** one theme/breakpoint contract, app bootstrap and session hydration, route map, role/capability navigation, desktop sidebar, tablet rail, mobile bottom nav, context switchers, breadcrumbs, search/command palette, notification/sync/profile menus, shared state and error components.

**Implementation status: PARTIAL.** The foundational shell and shared UI are implemented; the following phase exit criteria remain open and are not represented as complete.

| Item | Status | Evidence / remaining work |
|---|---|---|
| Canonical theme tokens and responsive breakpoints | DONE | `lib/core/theme/app_theme.dart` now owns the light/dark Material 3 themes and spacing, type, radius, elevation and control tokens. `lib/core/theme/tmg_breakpoints.dart` is the only referenced breakpoint source; the unused `lib/core/tmg_breakpoints.dart` was removed. |
| App bootstrap and session hydration | PRESERVED / NOT REWORKED | Existing startup and session/home selection remain in `lib/main.dart`; Phase 0 changed root theme/locale composition but did not redesign hydration, startup recovery or auth/session transitions. |
| Desktop/tablet/mobile shell | DONE | `lib/core/navigation/tmg_app_shell.dart` provides collapsible desktop navigation with a visible scrolling destination list, tablet rail, a maximum-five-item mobile bar, context controls, breadcrumbs, notification/profile menus and theme/language access. `test/tmg_app_shell_test.dart` verifies the three required viewport sizes and Arabic RTL at 200% text scale; a 20-destination desktop case scrolls to the final entry. |
| Notification label localization compatibility | DONE | `TmgNotificationCenter` accepts an optional count-label formatter; the shell supplies its localized formatter while existing consumers without localization delegates keep the prior label. Verified by `test/messaging/communications_hub_widget_test.dart` and the full suite. |
| Destination search | DONE | Ctrl/Cmd+K and the search entry open a palette containing only visible destinations; it filters the existing destination labels and does not fabricate results. Verified by `Ctrl+K opens the role-filtered destination palette` in `test/tmg_app_shell_test.dart`. |
| Shell visual QA | DONE FOR THE TESTED SHELL | The desktop search entry shows icon, localized label and `Ctrl+K` with semantic surface/foreground colors; light/dark and English/Arabic tests check visibility and primary-text contrast. Twelve baseline and twelve after widget goldens cover 375×812, 768×1024 and 1440×900. Dark dashboard cards/page controls remain Phase 2 debt, not Phase 0 fixes. The live browser page was at the app-lock screen, so manual interaction and device inspection remain UNVERIFIED. |
| Shared shell states | DONE | `lib/core/widgets/tmg_state_views.dart` adds semantic loading, empty, retryable error, offline and permission-denied widgets. Rendering, retry, and offline visibility are covered in `test/tmg_app_shell_test.dart`. |
| Existing role screens and status banners | DONE | `lib/main.dart` keeps the prior role-to-screen mappings and route handlers, and passes the existing governance, demo and daily-briefing banners into the shell. `test/responsive_layout_regression_test.dart` covers the integrated shell at phone, tablet and desktop widths. |
| Navigation authorization | PARTIAL | The shell filters through `TmgStore.canShowRouteInNavigation` (`lib/services/offline/tmg_store.dart`) and tests existing worker/supplier route restrictions. `lib/main.dart` still selects legacy destination sets using role strings; this is not a complete capability matrix, nor does it establish server-side authorization. Replace that mapping only after an authoritative destination-to-capability registry is defined. |
| Business and branch context | PARTIAL | Business choices use `ConversationAuthorizationService.canSwitchBusiness` and `TmgStore.switchActiveBusiness`. Branch identity is displayed from store state, but the control is deliberately read-only: the current store has no safe branch-switch API. Add a store-authorized branch-switch operation and tests before enabling it. |
| Route lifecycle and authorization coverage | PARTIAL | Existing `onGenerateRoute`/home behavior remains in `lib/main.dart`. Shell selection is local state; direct-link authorization, refresh/deep-link behavior, browser history, native back behavior and a complete actor/route matrix were not added in Phase 0. Existing navigation-gate tests remain in the verification set. |
| Localization and RTL | PARTIAL | New shell copy is in `lib/l10n/app_en.arb` and `lib/l10n/app_ar.arb`; generated localization APIs were regenerated. Arabic layout is verified. Luganda and Swahili use generated English fallbacks for these new keys and still require translation. Existing language-switcher menu copy is outside this change. |
| Accessibility and interaction audit | PARTIAL | Shared controls use the 48dp theme minimum and shell/state semantics are present; text scaling and keyboard palette opening are tested. A full screen-reader/focus-order audit, contrast measurement, tap-target audit across every shell action, and keyboard navigation through every menu are still required. |

**Tests run:** `flutter analyze` (clean); `flutter test test\\tmg_app_shell_test.dart test\\store_route_test.dart test\\capabilities\\capability_navigation_integrity_test.dart test\\capabilities\\capability_navigation_gate_test.dart test\\audit04_navigation_and_privacy_test.dart test\\responsive_layout_regression_test.dart` (**24 passed**; details in [CHANGELOG.md](./CHANGELOG.md)). The focused shell tests include viewport/RTL/text scale, route filtering, Ctrl+K, offline banner, theme callback, and loading/empty/error/permission states.

**Additional regression verification (2027-01-01):** the communications test file passed **5 tests**; web stability plus mobile responsive certification passed **34 tests**; `flutter test --timeout 120s` completed with **971 passed, 1 skipped, 0 failed**; `flutter analyze` was clean. The root cause and theme sizing review are recorded in [CHANGELOG.md](./CHANGELOG.md). Manual browser/device visual inspection remains unverified.

**Latest visual-QA verification (2027-01-01):** `flutter analyze` is clean; shell + screenshot-golden + responsive regression tests passed **31/31**. The latest full-suite attempts each reported **988 passed, 1 skipped, 1 failed**, with different failures. One was the existing 500,000-record timing assertion at 49,610 ms (45,000 ms limit); its isolated test file passed 3/3. Another was `step1_live_store_hydration_and_wiring_test.dart:77`, where the expected POS journal entry was absent after the test's 80 ms delay; the isolated file reproduced it. These financial/performance paths were not changed in this shell visual-QA work. Do not describe the current full suite as green; investigate those failures in their owning work before claiming Phase 0 exit.

**Phase exit:** NOT MET. Do not start Phase 1 until the partial capability/route/branch/accessibility criteria above are resolved or explicitly accepted with scope and security review. No module destination is treated as securely authorized solely because it is hidden in the shell.

**Next exact starting point (unchanged):** Define and approve the authoritative destination-to-capability registry, then replace the legacy role-string destination arrays in `lib/main.dart` and test the actor/route matrix. Review and approve/adjust the eight-group draft in [02_NAVIGATION_ARCHITECTURE.md](./02_NAVIGATION_ARCHITECTURE.md) as part of that registry work; do not implement grouping before approval. Keep branch switching disabled until a store-authorized branch-switch API exists; do not begin Phase 1 screens.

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
