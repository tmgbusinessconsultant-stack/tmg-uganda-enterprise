# Audit / Build Changelog

## 2027-01-01 — Phase 0 shell visual QA and reference principles

### What changed

- Fixed shell-only visual issues: desktop search now visibly presents icon, localized label and `Ctrl+K`; shell app-bar and sidebar surfaces follow the theme `ColorScheme`; desktop destination lists expose a scrollbar and scroll past five entries while mobile navigation remains capped at five.
- Captured and opened baseline/after widget screenshots at 375×812, 768×1024 and 1440×900, in light/dark and English/Arabic. The golden fixture uses bundled Noto Sans fonts and the existing BOSS dashboard to expose remaining page-level contrast debt.
- Recorded Phase 2 dashboard contrast and in-page control overlap as deferred debt. The user-reported yellow-on-card issue was not reproduced in this capture set and is not marked fixed.
- Documented Zoho Books as a source of general operator-interface principles only. TMG should use its own brand and information architecture; the grouped navigation proposal remains draft-only pending product-owner approval.
- Updated the current shell rows in `01_SCREEN_INVENTORY.md`, implementation/debt notes in `02_NAVIGATION_ARCHITECTURE.md`, `03_DESIGN_SYSTEM_SPEC.md`, and `04_SCREEN_BY_SCREEN_BUILD_PLAN.md`, plus current verification and the next starting point in `00_TMG_WORLD_CLASS_AUDIT.md` and `05_BUILD_ROADMAP.md`.

### Files

- Shell/localization: `lib/core/navigation/tmg_app_shell.dart`, `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`, generated localization Dart files.
- Tests/captures: `test/tmg_app_shell_test.dart`, `test/tmg_app_shell_visual_test.dart`, and `docs/audit/screenshots/phase0/` (12 baseline and 12 after PNGs).
- Audit: `docs/audit/00_TMG_WORLD_CLASS_AUDIT.md`, `docs/audit/01_SCREEN_INVENTORY.md`, `docs/audit/02_NAVIGATION_ARCHITECTURE.md`, `docs/audit/03_DESIGN_SYSTEM_SPEC.md`, `docs/audit/04_SCREEN_BY_SCREEN_BUILD_PLAN.md`, `docs/audit/05_BUILD_ROADMAP.md`, `docs/audit/CHANGELOG.md`.

### Tests and checks run

- `flutter test --timeout 120s test/tmg_app_shell_test.dart test/tmg_app_shell_visual_test.dart test/responsive_layout_regression_test.dart` — **31 passed**.
- `flutter analyze` — clean, no issues.
- `flutter test --timeout 120s` — run twice; each run reported **988 passed, 1 skipped, 1 failed**, with a different failure each time:
  - First run: `test/intelligence/p3_p5_scale_and_dr_verification_test.dart` exceeded its 45,000 ms threshold at 49,610 ms. Running that file separately passed **3 tests**.
  - Second run: `test/step1_live_store_hydration_and_wiring_test.dart:77` expected one POS journal entry after 80 ms but found zero. Running that file separately reproduced the failure.
- No tests were removed, skipped, weakened, or edited in this visual-QA step.

### Not verified / remaining

- The full suite is currently **not green**; investigate the financial-wiring assertion in its owning work before declaring Phase 0 exit. The scale test's full-run timing failure did not reproduce when isolated.
- Live Chrome remained at the app-lock/PIN entry after the debug launch failed to attach. Manual shell-control interaction, live resizing, full screen-reader review, and physical-device inspection remain **UNVERIFIED**. No PIN was guessed or bypassed.
- The dark dashboard quick-link title and section heading, page-vs-shell controls, and the reported yellow-on-card example remain Phase 2 review items; only the shell surface/search defects were fixed here.
- No commit was created.

## 2027-01-01 — Phase 0 regression repair and working rules

### What changed

- Fixed a regression where the reusable notification widget called `AppLocalizations.of(context)` directly. Existing callers without generated localization delegates received a null-check `TypeError`; the incomplete widget build then appeared as extreme `RenderFlex` overflows in the communications hub.
- Made the notification label an optional count formatter on `TmgNotificationCenter`. The app shell supplies its localized formatter; legacy callers retain the existing `Alerts (count)` label without needing an `AppLocalizations` ancestor.
- Added `.github/muse-instructions.md` with the requested TMG working rules.
- Recorded this regression evidence in `00_TMG_WORLD_CLASS_AUDIT.md` and `05_BUILD_ROADMAP.md`. Phase 0 remains partial and Phase 1 has not started.

### Theme sizing review

The `app_theme.dart` diff was reviewed against `HEAD`. Sizing-affecting changes are:

- `TmgType.caption` and `TmgType.kpiLabel` font size increased from 11 to 12; the new explicit `textTheme` also applies TMG text styles to standard Material text roles.
- `TmgControlTokens.controlHeightMd` increased from 44 to 48.
- `ListTileThemeData` sets 16 px horizontal content padding, 8 px minimum vertical padding and a 48 px minimum tile height.
- `InputDecorationTheme` sets a 48 px minimum height; horizontal content padding increases from 12 to 16 px, while vertical padding remains 12 px.
- Filled, elevated, outlined and text buttons receive a 48-by-48 minimum size; icon buttons receive a 48-by-48 minimum and padded tap target.
- Divider space/thickness are explicitly 1 px; cards use zero margin; bottom sheets show a drag handle.
- Dialog, snackbar and navigation label styles now use explicit TMG text styles; navigation rail icons use 24 px icons.
- New spacing-step and hero-radius constants were added, but constants alone do not impose layout constraints.
- No `Size.infinite` or `double.infinity` value was found in `app_theme.dart`.

These theme changes were not the source of the reproduced exception/overflow. The localization dependency in the notification widget was.

### Files

- App: `lib/widgets/tmg_notification_center.dart`, `lib/core/navigation/tmg_app_shell.dart`.
- Rules: `.github/muse-instructions.md`.
- Audit: `docs/audit/00_TMG_WORLD_CLASS_AUDIT.md`, `docs/audit/05_BUILD_ROADMAP.md`, `docs/audit/CHANGELOG.md`.

### Tests and checks run

- `flutter test --reporter expanded test/messaging/communications_hub_widget_test.dart` — **5 passed**.
- `flutter test --reporter expanded test/web_stability_buttons_and_speed_test.dart test/mobile_p0_responsive_certification_test.dart` — **34 passed**; includes the 320 px / 100% and 200% text-scale cases, Arabic RTL certification, and desktop/tablet/mobile stability tests.
- `flutter test --timeout 120s` — **971 passed, 1 skipped, 0 failed**.
- `flutter analyze` — clean, no issues.
- `dart format` on the two modified Dart files — completed; no formatting changes were needed.

### Not verified / remaining

- Manual browser/device visual inspection, release build, production web bundle, and performance profiling were not run. Widget tests exercised the recorded sizes and text scales; that is not a manual visual audit.
- Full screen-reader/focus-order, contrast and rendered hit-target audits remain.
- Legacy role-string destination mapping is not server authorization; deep-link/history/back coverage is incomplete.
- Branch switching remains read-only because the store has no safe branch-switch API.
- Luganda and Swahili shell strings still use English fallbacks.
- Phase 0 remains **PARTIAL**; the next starting point remains the authoritative destination-to-capability registry. Phase 1 was not started.

## 2027-01-01 — Phase 0: Product foundations and shell

### What changed

- Consolidated the theme tokens and light/dark themes in `lib/core/theme/app_theme.dart`; retained `lib/core/theme/tmg_breakpoints.dart` as the sole breakpoint source and removed `lib/core/tmg_breakpoints.dart`.
- Added the responsive shell and Ctrl/Cmd+K destination palette in `lib/core/navigation/tmg_app_shell.dart`, plus reusable state widgets in `lib/core/widgets/tmg_state_views.dart`.
- Wired the shell around existing role workspaces and status banners in `lib/main.dart`; added a side-effect-free route-visibility check in `lib/services/offline/tmg_store.dart`.
- Added English and Arabic shell strings and regenerated `lib/l10n/app_localizations*.dart`. Luganda and Swahili generated shell strings remain English fallbacks.
- Added/updated focused shell, route and integrated responsive tests.
- Synchronized the audit documents: `00_TMG_WORLD_CLASS_AUDIT.md`, `01_SCREEN_INVENTORY.md`, `02_NAVIGATION_ARCHITECTURE.md`, `03_DESIGN_SYSTEM_SPEC.md`, and `05_BUILD_ROADMAP.md`.

### Files

- App: `lib/core/theme/app_theme.dart`, `lib/core/theme/tmg_breakpoints.dart` (canonical; unchanged source), removed `lib/core/tmg_breakpoints.dart`, `lib/core/navigation/tmg_app_shell.dart`, `lib/core/widgets/tmg_state_views.dart`, `lib/main.dart`, `lib/services/offline/tmg_store.dart`, `lib/widgets/tmg_notification_center.dart`.
- Localization: `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb`, and generated `lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_en.dart`, `lib/l10n/app_localizations_ar.dart`, `lib/l10n/app_localizations_lg.dart`, `lib/l10n/app_localizations_sw.dart`.
- Tests: `test/tmg_app_shell_test.dart`, `test/store_route_test.dart`, `test/responsive_layout_regression_test.dart`.
- Audit: `docs/audit/00_TMG_WORLD_CLASS_AUDIT.md`, `docs/audit/01_SCREEN_INVENTORY.md`, `docs/audit/02_NAVIGATION_ARCHITECTURE.md`, `docs/audit/03_DESIGN_SYSTEM_SPEC.md`, `docs/audit/05_BUILD_ROADMAP.md`, `docs/audit/CHANGELOG.md`.

### Tests and checks run

- `flutter analyze` — clean, no issues.
- `flutter test test\\tmg_app_shell_test.dart test\\store_route_test.dart test\\capabilities\\capability_navigation_integrity_test.dart test\\capabilities\\capability_navigation_gate_test.dart test\\audit04_navigation_and_privacy_test.dart test\\responsive_layout_regression_test.dart` — **24 tests passed**.
- `dart format` on touched Dart files — completed.
- `git diff --check` — completed with no whitespace errors.
- `flutter gen-l10n` — completed; reported **44 untranslated messages each** for Luganda and Swahili.

### Not verified / remaining

- The full test suite, release build and production/web bundle were not run.
- No physical-device/browser visual, performance or network/offline integration session was run.
- Full screen-reader/focus-order, contrast and rendered hit-target audits remain.
- Legacy role-string destination mapping is not server authorization; direct-link/history/back coverage is incomplete.
- Branch switching remains read-only because the store has no safe branch-switch API.
- Luganda and Swahili shell translations are not complete.
- Phase 0 remains **PARTIAL**; Phase 1 was not started.

## 2027-01-01 — Submission report Section 11: role × industry model

### What changed

- Added Section 11 to `docs/audit/08_AGENT_SUBMISSION.md`, distinguishing checked-in model/routing evidence from proposed product behavior.
- Documented `BusinessTypeConfig` versus regional `MarketConfig`, configured and cross-cutting industry domains, per-screen UI-literal occurrence counts, current naming gaps, and a proposed role × industry function contract.
- Added evidence for current role destinations, misroutes, sector screens/actions, generic customer/terminal labels, and missing approval/never-show policy. No implementation recommendation is represented as completed behavior.

### Files

- Audit report: `docs/audit/08_AGENT_SUBMISSION.md`
- Changelog: `docs/audit/CHANGELOG.md`

### Tests and checks run

- No application tests, analyzer, build, or browser session were run; this was a documentation-only audit update.
- A read-only regex count over six primary role screens confirmed the literal-occurrence values recorded in Section 11. These counts are not unique-string or English-only counts.

### Not verified / remaining

- Industry workflows' production completeness, runtime role access, domain-specific approval policy, and role-by-industry authorization are **UNVERIFIED**.
- Proposed role actions and names require product-owner approval; no app code was changed.
- No commit was created.
## End-to-End Integration & Production Hardening (eat/enterprise-modernization -> main)
- **TmgStore Worker Role & Credential Wiring (AUTH-01):** TmgStore.addWorkerToBranch now provisions workers using WorkerModel.withSaltedPin (10,000-iteration PBKDF2 + random salt) while preserving the assigned EnterpriseRole code; loginAsWorker and loginAsServerActor resolve full departmental roles and reject revoked members.
- **Persistent Revocation Tombstones & Active Session Termination (LIFE-01):** EnterpriseMembershipService persists revision floors and revocation tombstones to Hive (enterprise_membership_revocations_v1) and hydrates at startup; EnterpriseRoleLifecycleService.revokeEmployeeAssignmentAndSession bumps sessionGeneration and logs out active sessions immediately.
- **Production Departmental Login & Routing (UX-01):** AuthGateScreen and lib/main.dart (_buildRoleWorkspace) route authenticated departmental staff (HR_MANAGER, DOCUMENT_CONTROLLER, ACCOUNTING_MANAGER, PROCUREMENT_MANAGER, COMPLIANCE_OFFICER, AUDITOR) directly into RoleTailoredWorkspaceScreen displaying their stored assignment department.
- **HR Persistence & Two-Way Power BI Slicer Alignment (GOV-01, BI-02):** Added EnterpriseHrWorkforceEngine.hydrateFromDisk() to TmgStore.initOfflineStorage() and unified BossDashboardScreen / PowerBiSuite reporting-period values (DAY, WEEK, MONTH, YEAR).
- **Global Language Switcher & Locale Persistence (EN, AR RTL, SW, LG):** Added TmgLanguageSwitcherButton to AuthGateScreen, wired Listenable.merge([_store, _platform]) in lib/main.dart for immediate MaterialApp(locale: ...) rebuilds, and persisted preferred_language_code in TmgStore Hive storage.
## Enterprise Document Control & Records Governance Upgrade (Aconex / SharePoint Standard)
- **Controlled Register & Lifecycle (enterprise_document.dart, document_approval_service.dart):** Added auto-numbered controlled register codes (documentNumber), PUBLISHED and SUPERSEDED workflow states, separation-of-duties approval checks (blocking self-approval), and formal transmittal issuance + recipient acknowledgment receipts (issueTransmittal / cknowledgeTransmittal).
- **Legal-Hold & Immutability Enforcement (document_repository.dart, document_governance_service.dart, enterprise_retention_legal_hold_engine.dart):** Enforced legal-hold and published-record immutability locks across all edit, restore, and delete repository mutations; restricted Legal Hold placement/release to COMPLIANCE_OFFICER / BOSS; added scoped ecordReference holds and Hive persistence (enterprise_retention_holds_v1).
- **Role Matrix & Navigation Alignment (document_permissions.dart, lib/main.dart):** Aligned TmgUserContext.permissionsForRole across all 8 enterprise roles and wired both the Document Control Center (/workplace) and Controlled Document Vault (/documents) into DOCUMENT_CONTROLLER navigation.
## Enterprise Accounting, Treasury & Financial Reconciliation Controls
- **Zero-Delta Refund Reconciliation (inancial_reconciliation_service.dart):** Fixed full and partial receipt refund aggregation so ReceiptStatus.refunded nets to  .00 instead of -1.0x, keeping POS receipt totals and daily sales records reconciled with zero drift.
- **VAT Liability Split & Blocking Reconciliation Exceptions (enterprise_financial_orchestrator.dart, enterprise_account_ledger_service.dart):** Split POS sales tax into VAT Payable (2100) vs. Net Revenue (4000), and routed bank/provider statement discrepancies into AccountLedgerStateBucket.reconciliationException so discrepant funds are automatically withheld from withdrawal.
- **Closed-Period Lock & GL RBAC Guard (enterprise_accounting_engine.dart, 	mg_store.dart):** Enforced fiscal-period close locks (AccountingPeriodClosedException) and EnterpriseRbacEngine checks on postJournalEntry (blocking AUDITOR and unauthorized roles at the service boundary) plus automatic GL reversal entries on POS receipt voids.
## Supply Chain, Procurement, Inventory Valuation & GRN Controls
- **Aggregated POS SKU Stock & Expiry Blocking (	mg_store.dart):** Aggregated cart demand per SKU across duplicate cart lines before checkout to eliminate multi-line oversells, blocked expired items at POS checkout, and aligned pharmacy dispensing (dispenseRxLines) with CatalogItemModel.isExpired same-day expiry rules.
- **Procurement RBAC & Three-Way GRN Enforcement (procurement_engine.dart, 	mg_store.dart):** Authorized PROCUREMENT_MANAGER across PR approval, PO issuance, and GRN receipt; restricted WORKER and AUDITOR from direct GRN confirmation, catalog item creation, and supplier balance updates; required non-empty supplier invoice references on GRN receipt and recorded SUPPLIER_BALANCE_UPDATED audit entries.
- **Branch Transfer Validation (	mg_store.dart):** Validated that both source and destination ranchId belong to the active business before executing inter-branch stock transfers.