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
- [ ] Nested cards: analytics Card inside page, docs card inside analytics card
- [x] Verify Water Utility button hidden for retail (module guard)
- [ ] Verify ACTION REQUIRED TODAY chips: counts correct, destinations correct
- [x] Alerts empty state + plain heading
- [ ] boss_dashboard_screen.dart is 4137 lines: extract sections to widgets
- [ ] agriculture config indentation broken in business_types.dart (cosmetic)

## Industries
- [ ] Per-industry research pass before building screens (see industry_standards.md)
- [ ] shortLabel per industry in BusinessTypeConfig (replace split hack)- [x] ACTION REQUIRED heading renders after its chips (order inverted)
- [x] ACTION REQUIRED has no empty state when inspector returns none
- [ ] Verify notification badge position/clipping in final test
- [x] PowerBiSuite repeats KPI cards (GROSS REVENUE/TRUE NET PROFIT) duplicating KPI row above
- [ ] power_bi_chart.dart 2560 lines: split by chart type
- [x] Boss: PerformanceInspectorEngine.inspect() called 3x per build; cache once
- [x] Boss: ACTION REQUIRED chips show zero counts; hide zero or rename
- [ ] Boss 4118 lines: split dialogs/hub/personal into files
- [x] Boss: Reports card + Open Suite card + Operations hub = triple entry to same suite
- [ ] Boss: STOCK & EXPIRY section industry-gate (water/sacco/school)
