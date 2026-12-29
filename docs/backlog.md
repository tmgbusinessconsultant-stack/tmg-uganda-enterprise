# TMG Backlog: Errors & Missing Features

Rule: anything spotted during flow is recorded here, fixed in flow order,
checked off with date. Nothing relies on memory.

## Boss Dashboard (retail reference)
- [x] Low-stock KPI wrong delta arrow/color
- [x] Header industry chip truncation (full title in 165px)
- [x] Duplicate headings: SALES, PROFIT & AI ANALYTICS + BUSINESS PERFORMANCE & ANALYTICS stacked
- [x] Analytics chip repeats full industry title (truncates)
- [x] KPI sparkline uses last 14 records, not last 14 days (misleading if multiple records/day)
- [x] Delta label adds warning sign on top of red color (redundant encoding)
- [x] Profit KPI label too long: PROFIT BEFORE COGS 30D truncates on phone
- [x] Nested cards: analytics Card inside page, docs card inside analytics card
- [x] Verify Water Utility button hidden for retail (module guard)
- [x] Verify ACTION REQUIRED TODAY chips: counts correct, destinations correct
- [x] Alerts empty state + plain heading
- [x] boss_dashboard_screen.dart extract sections (4253->2920, part file)
- [x] agriculture config indentation broken in business_types.dart (cosmetic)

## Industries
- [ ] Per-industry research pass before building screens (see industry_standards.md)
- [x] shortLabel per industry in BusinessTypeConfig (replace split hack)- [x] ACTION REQUIRED heading renders after its chips (order inverted)
- [x] ACTION REQUIRED has no empty state when inspector returns none
- [ ] Verify notification badge position/clipping in final test
- [x] PowerBiSuite repeats KPI cards (GROSS REVENUE/TRUE NET PROFIT) duplicating KPI row above
- [ ] power_bi_chart.dart 2560 lines: split by chart type
- [x] Boss: PerformanceInspectorEngine.inspect() called 3x per build; cache once
- [x] Boss: ACTION REQUIRED chips show zero counts; hide zero or rename
- [x] Boss split dialogs/hub/personal into boss_dashboard_sections.dart
- [x] Boss: Reports card + Open Suite card + Operations hub = triple entry to same suite
- [x] Boss: STOCK & EXPIRY section industry-gate (water/sacco/school)

- [ ] Industry gating audit: signup-selected industry only on dashboard/visual/modules, config-gated tools, tenant can change industry, no all-industry display; then research per-industry gaps vs production SaaS (Shopify/Square/SAP/Odoo) before building missing screens

- [x] RetailKpiEngine: stockout rate, sell-through, GMROI, turnover (docs/industries/retail.md)

- [ ] Water: capture produced/bulk-meter volume per zone-period so NRW computes; wire WaterKpiEngine card water-only

- [ ] Pharmacy: capture unfilled prescription requests for true fill rate

- [ ] Restaurant: actual food cost via inventory counts + waste log; period-scope payroll for labour%

- [ ] Hardware: credit settlement/amountPaid on receipts so DSO is true receivables

- [ ] SACCO: installment schedule + provisioning for true PAR30/collection

- [ ] Service: appointments model for utilization/rebooking/no-show

- [ ] Rentals: lease dates for vacancy days/renewal rate

- [ ] School: capacity/attendance/retention fields

- [x] Fuel: pump meter + tank dip for wet-stock/shift variance

- [x] Agriculture: acres/yield/outgrower payout fields

- [x] Logistics: trip model (km, empty km, fuel, OTIF, vehicle)

## Audit 2026-12-29 (docs vs code)
- [x] Sector workspaces: pharmacy, restaurant, school, fuel, agriculture, logistics, service, trade
- [x] Marketplace phases 1-4: safety, identity, order engine, seller orders
- [ ] Marketplace phases 5-8: money, delivery, sector variants, global
- [x] Water/SACCO/Rentals re-audit vs SCREEN_STANDARD
- [ ] Localization 4b-4f + EXTRA (see LOCALIZATION_MISSING.md)
- [ ] FINAL: build+deploy, device QA admin Google login + demo no permission errors

