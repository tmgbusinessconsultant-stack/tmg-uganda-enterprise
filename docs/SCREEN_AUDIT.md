# Screen Audit 2026-12-29 (vs SCREEN_STANDARD.md)
Dedicated: water(7 screens), sacco(680L), rentals(551L) - re-audit pending
Partial tab in sectors/industry_modules_screen.dart(955L): pharmacy Rx, school students, restaurant kitchen
Generic fallback operations/business_operations_screen.dart(1050L):
  retail, hardware, fuel, agriculture, logistics, service
Retail worker_terminal 2714L exists (worker side, not boss workspace)
Routing: dashboard/boss_dashboard_sections.dart _openSectorWorkspace
Build order: pharmacy, restaurant, school, fuel, service, logistics,
  agriculture, hardware, retail-boss, then water/sacco/rentals re-audit
Per screen: research -> spec+states -> model/store -> screen -> tests -> device QA
