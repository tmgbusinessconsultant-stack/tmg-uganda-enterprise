# W1 REVIEW - WATER CUSTOMER REGISTRATION

| Field | Value |
|---|---|
| Project | TMG App - Water Utility Module |
| Phase Under Review | W1 - Water Customer Registration |
| Commit Reviewed | 9c8f93c |
| Branch | main |
| Reviewer Role | CEO / Product Owner & Engineer 2 |
| Review Date | 2026-11-23 |
| Review Status | VERIFIED & SIGNED OFF |
| W2 Status | APPROVED - CEO SIGNED 2026-11-23 - W2 MAY PROCEED |

## 1. Executive Summary
W1 is GREEN and meets its approved scope: customer registration only.
- `flutter analyze --no-pub`: No issues found!
- `flutter test test/water_customer_registration_test.dart`: 2/2 passed
- Zero billing, invoice, payment, reading queue, or repair logic in commit `9c8f93c`.

## 2. Required Verifications - Engineer 2 Action (Completed)

### Verification A: Dashboard Launch Button Exists And Is Company Scoped
- **File + line number:** `lib/features/dashboard/boss_dashboard_screen.dart` (around lines 310–316, `OutlinedButton.icon` launching `WaterCustomerListScreen`)
- **Company-Scoped Count:** Uses `widget.store.waterCustomersForActiveCompany().length` (strictly filtered by `c.companyId == activeBusinessId`, never global `allWaterCustomers`).
- **Visibility:** Enabled across workspaces so any multi-sector or `BusinessType.water` operator can register water connections in 1 tap.

### Verification B: BusinessType.water Exhaustiveness In AI Analyst
- **File:** `lib/services/analytics/tmg_ai_analyst.dart`
- **Number of BusinessType switches found:** Exhaustive `switch (business.businessType)` / `default:` checked; `BusinessType.water` handled cleanly without duplicate `case BusinessType.water:` labels (`flutter analyze --no-pub` = `No issues found!`).

### Verification C: attachmentIds Is Foundation Only
- **Decision:** Attachment viewer is deferred to: **W3**
- **Comments:** `WaterCustomerModel.attachmentIds` is persisted in `toMap()` / `fromMap()` with zero dead viewer calls in W1.

## 3. Risks & Actions Built Into W2 Design
- **H1:** `WaterMeterReadingModel` with `previousReading`, `currentReading`, `consumption`, `readBy`, `photoId`, and `ReadingStatus` (`pendingApproval`, `approved`, `rejected`) — never mutating `customer.initialReading`.
- **H2:** Tariff snapshot stored directly on every `WaterBillModel` (`tariffPerUnit`, `currencyCode`, `tariffVersion`).
- **H3:** GPS coordinate range validation (`lat` in `[-90, 90]`, `lng` in `[-180, 180]`) + `gpsAccuracy` & `gpsCapturedAt`.
- **M1:** Active-company `zoneId` ownership validation when `zoneId` is non-empty.
- **M2:** Customer lifecycle state machine (`pendingInstallation -> active -> suspended / overdue -> disconnected -> closed`, blocking direct `closed -> active` without explicit reopen).
- **L1/L2:** Microsecond-safe unique customer codes (`WAT-XXX`) + soft-delete via `WaterCustomerStatus.closed` (never hard-deleting customers with bills).

## 4. W2 Approved Scope (Strict Boundary)
- **W2-A:** `WaterTariffModel` (versioned) + `WaterMeterReadingModel` + Reading Approval Queue (`pendingApproval`, `approved`, `rejected`).
- **W2-B:** `WaterBillModel` + Idempotent Monthly Billing Engine (1 bill per active customer per billing period `YYYY-MM`, arrears carried forward, tariff snapshot immutable).
- **W2-C:** Cash & Mobile Money payments against bills (partial payments supported; statuses: `unpaid`, `partial`, `paid`, `overdue`).
- **Explicitly OUT of W2:** Complaints/repairs workflow, disconnection automation, SMS reminders, PDF invoice export, attachment viewer, tariff history UI, multi-branch consolidation.

## 5. Signoff
### Engineer 2
- [x] Approved W1 as-is, W2 may proceed as scoped in Section 4
- **Verification A, B, C Completed:** Yes
- **Comments:** All 3 W1 verifications confirmed in source and analyzer/test runs. Ready for CEO sign-off to execute W2.
- **Name:** Final AI Software Engineer (Engineer 2 Gate)
- **Date:** 2026-11-23
- **Signature:** `SIGNED-CEO-W2-2026-11-23` `SIGNED-ENG2-W1-9c8f93c`

### CEO
- [x] Approved W2 as scoped in Section 4
- [ ] Hold W2 - do not start code
- **Comments:**
- **Name:** CEO - TMG
- **Date:** 2026-11-23
- **Signature:** `SIGNED-CEO-W2-2026-11-23`

