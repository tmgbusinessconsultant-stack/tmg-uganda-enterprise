# TMG Screen Inventory

## Counting rules and caveats

Static inspection found **90 named widget declarations** whose class names end in a page/screen/dialog/sheet/portal/hub/workspace/wizard/gate/terminal/center term. This candidate scan intentionally includes embedded dashboard cards, banners and shared UI widgets that are not independent routes. The inventory marks those as embedded. A static regex found **208 invocations** of `showDialog` (148) and `showModalBottomSheet` (60) across 73 Dart files; the complete per-call-site index is below. Repeated invocations are not 208 unique designs. Inline anonymous dialogs may share one visual pattern, so the invocation count and named-component count are separate. No canonical route manifest exists; `Route` therefore reports actual root/tab/push behavior or says “no stable URI observed”. No runtime visual/state test was performed.

**State and responsive columns:** `N*` means this static audit did not establish all requested states/responsive variants; it does **not** assert the feature is completely absent. `Y` in Tests means an obviously relevant test file was present by its name; `N*` means no dedicated matching UI test was established in this audit, not that no indirect test reaches the code. Every current implementation is marked MIXED/uncertified until the per-screen acceptance checks in [04_SCREEN_BY_SCREEN_BUILD_PLAN.md](./04_SCREEN_BY_SCREEN_BUILD_PLAN.md) pass.

Common shell/navigation evidence: role arrays are in [main.dart](../../lib/main.dart#L673), bottom navigation in [main.dart](../../lib/main.dart#L1321); named route handling is limited to developer/partner/supplier guards in [main.dart](../../lib/main.dart#L386).

## Phase 0 shell/navigation update — 2027-01-01

The original inventory count of 90 named UI candidates is retained as the audit baseline; these subsequently added shared components are recorded here rather than silently changing the count. No module-screen status is changed by this update.

| Component | Inventory treatment | Current status | Evidence |
|---|---|---|---|
| Responsive app shell | Shared shell, not a new business-module screen | IMPLEMENTED: desktop collapsible sidebar with visible scrolling, tablet rail, and mobile navigation capped at five destinations. The desktop search entry shows its localized label and `Ctrl+K` hint in light/dark and English/Arabic. Authorization is still partial. | [tmg_app_shell.dart](../../lib/core/navigation/tmg_app_shell.dart); `desktop sidebar scrolls all destinations beyond the first five`, `mobile bottom navigation remains capped at five destinations`, and the search visibility/contrast test in [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart) (light/dark × English/Arabic); 12 baseline and 12 after widget goldens in [phase0 screenshots](./screenshots/phase0/). |
| Destination palette | Shared navigation utility, not a resource-search screen | IMPLEMENTED: Ctrl/Cmd+K filters only currently visible destination labels; no global business-resource search is claimed. | [tmg_app_shell.dart](../../lib/core/navigation/tmg_app_shell.dart); `Ctrl+K opens the role-filtered destination palette` in [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart). |
| Loading, empty, retryable error, offline and permission-denied widgets | Reusable state components, not five additional routes | IMPLEMENTED as components; module-by-module use and every module's state coverage remain unverified. | [tmg_state_views.dart](../../lib/core/widgets/tmg_state_views.dart); `empty and retryable error states render accessibly` and `offline banner follows the store connection state` in [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart). |
| Business/branch context, notification entry and profile actions | Shared shell controls | PARTIAL: business switching uses existing authorization; branch context is read-only; notification entry opens the existing alert center, not a new inbox route. | [tmg_app_shell.dart](../../lib/core/navigation/tmg_app_shell.dart), [tmg_store.dart](../../lib/services/offline/tmg_store.dart), [tmg_notification_center.dart](../../lib/widgets/tmg_notification_center.dart). |

## Landing / Marketing — 3

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 1 | Market gate | [market_gate_screen.dart — `TmgMarketGateScreen`](../../lib/features/authentication/market_gate_screen.dart#L8) | Root/home branch; no stable URI | New visitor / market selector | Region/market entry | MIXED | N* | N* | N* |
| 2 | Marketing media studio | [marketing_media_studio_screen.dart — `MarketingMediaStudioScreen`](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_media_studio_screen.dart#L165) | Parent workspace / imperative | Business owner, marketer | Media creation/library workflow | MIXED | N* | N* | Y (studio/media test family) |
| 3 | Video studio workspace | [marketing_video_studio_workspace.dart — `MarketingVideoStudioWorkspace`](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_video_studio_workspace.dart#L10) | Nested in marketing studio | Marketer | Video timeline/preview workspace | MIXED / embedded | N* | N* | Y (studio timeline/render tests) |

**Landing implementation note:** the marketing landing is assembled from `UnifiedTopNavBar`, `UnifiedHeroSection`, pricing and overview sections in [unified_landing_sections.dart](../../lib/features/authentication/landing/unified_landing_sections.dart#L15); it is composed by the auth gate, not a separately named route or an extra screen count.

## Auth / Onboarding — 6

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 4 | Authentication / landing gate | [auth_gate_screen.dart — `TmgAuthGateScreen`](../../lib/features/authentication/auth_gate_screen.dart#L39) | Root `home` when no active personal/partner/tenant session | Owner, staff, personal, supplier entry | Sign-in, registration, workspace access | MIXED | N* | N* | Y (`auth_*`, account-continuity suites) |
| 5 | Local app-lock entry | [app_lock_entry_screen.dart — `TmgAppLockEntryScreen`](../../lib/features/authentication/app_lock_entry_screen.dart#L38) | Root on non-web entry path | Owner, worker, partner, supplier | PIN/biometric unlock, recovery | MIXED | N* | N* | Y (`app_lock_entry_screen_test`) |
| 6 | Verified email identity dialog | [verified_email_identity_dialog.dart — `_VerifiedEmailIdentityDialog`](../../lib/features/authentication/verified_email_identity_dialog.dart#L22) | Modal from auth/identity flows | Owner / identity holder | Verify cloud identity | MIXED / dialog | N* | N* | Y (auth cloud tests) |
| 7 | First-run onboarding wizard | [first_run_wizard_sheet.dart — `FirstRunOnboardingWizard`](../../lib/features/onboarding/first_run_wizard_sheet.dart#L24) | Modal launched from auth/first run | New owner | Create business, PINs, starter sector data | MIXED / wizard | N* | N* | Y (`auth_wizard_test`) |
| 8 | Developer auth gate | [developer_auth_gate.dart — `DeveloperAuthGate`](../../lib/features/developer_auth/developer_auth_gate.dart#L27) | `/developers`, `/developer-portal` guard target | Authorized developer | Protect developer workspace | MIXED | N* | N* | Y (developer portal test family) |
| 9 | Buyer authenticated workspace gate | [byok_main.dart — `BuyerAuthenticatedWorkspaceGate`](../../lib/byok_main.dart#L104) | Separate BYOK app entry | Buyer / BYOK user | Gate buyer workspace until identity/session is ready | MIXED / separate entry point | N* | N* | N* |

## Boss / Admin Dashboard — 13

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 10 | Boss dashboard | [boss_dashboard_screen.dart — `BossDashboardScreen`](../../lib/features/dashboard/boss_dashboard_screen.dart#L82) | BOSS default tab 0; ADMIN tab 1; accountant tab 1 | Owner, delegated leadership | Business overview and actions | MIXED | N* | N* | Y (`boss_dashboard_modernization_test`, dashboard suites) |
| 11 | CEO cockpit | [ceo_cockpit_screen.dart — `CeoCockpitScreen`](../../lib/features/dashboard/widgets/ceo_cockpit_screen.dart#L17) | Nested dashboard / push | CEO, board / executive | Executive metrics and decision view | MIXED / nested | N* | N* | Y (`ceo_cockpit_widget_test`) |
| 12 | Role-tailored workspace | [role_tailored_workspace_screen.dart — `RoleTailoredWorkspaceScreen`](../../lib/features/enterprise/role_tailored_workspace_screen.dart#L17) | Parent workspace / push | Role-specific staff/manager | Tailored work home | MIXED | N* | N* | Y (`phase6_role_tailored_workspace_test`) |
| 13 | Platform admin panel | [admin_panel_screen.dart — `TmgAdminPanelScreen`](../../lib/features/admin/admin_panel_screen.dart#L33) | ADMIN tab 0 | Platform administrator | Platform/tenant oversight | MIXED | N* | N* | Y (`admin_global_and_delete_test`, platform tests) |
| 14 | Admin audit & health center | [admin_audit_health_center.dart — `AdminAuditAndHealthCenter`](../../lib/widgets/admin_audit_health_center.dart#L22) | Embedded/admin action | Platform admin / owner as allowed | Health, audit and controls | MIXED / embedded | N* | N* | Y (audit/health suites) |
| 15 | Dashboard intelligence approval sheet | [dashboard_intelligence_approval_sheet.dart — `DashboardIntelligenceApprovalSheet`](../../lib/widgets/dashboard_intelligence_approval_sheet.dart#L8) | Modal from dashboard insight | Owner / approver | Approve a proposed action | MIXED / modal | N* | N* | Y (dashboard intelligence suite) |
| 16 | Executive quick hub card | [executive_quick_hub_card.dart — `ExecutiveQuickHubCard`](../../lib/features/platform_v2/presentation/executive_quick_hub_card.dart#L12) | Embedded dashboard card | Owner / executive | Quick links to executive tools | MIXED / embedded card | N* | N* | N* |
| 17 | Admin executive quick hub card | [admin_executive_quick_hub_card.dart — `AdminExecutiveQuickHubCard`](../../lib/features/platform_v2/presentation/admin_executive_quick_hub_card.dart#L8) | Embedded admin card | Platform admin | Quick links to platform tools | MIXED / embedded card | N* | N* | N* |
| 18 | External partner portal card | [external_partner_portal_card.dart — `ExternalPartnerPortalCard`](../../lib/features/dashboard/widgets/external_partner_portal_card.dart#L7) | Embedded dashboard card | Owner / admin | Partner portal entry | MIXED / embedded card | N* | N* | Y (phase 110 test) |
| 19 | Enterprise notification center card | [enterprise_notification_center_card.dart — `EnterpriseNotificationCenterCard`](../../lib/features/dashboard/widgets/enterprise_notification_center_card.dart#L7) | Embedded dashboard card | Owner / manager | Notifications overview entry | MIXED / embedded card | N* | N* | Y (phase 112 test) |
| 20 | Enterprise document center card | [enterprise_document_center_card.dart — `EnterpriseDocumentCenterCard`](../../lib/features/dashboard/widgets/enterprise_document_center_card.dart#L12) | Embedded dashboard card | Owner / approver | Document workflow entry | MIXED / embedded card | N* | N* | Y (phase 101 test) |
| 21 | Enterprise API integration card | [enterprise_api_integration_hub_card.dart — `EnterpriseApiIntegrationHubCard`](../../lib/features/dashboard/widgets/enterprise_api_integration_hub_card.dart#L7) | Embedded dashboard card | Owner / developer | Integration hub entry | MIXED / embedded card | N* | N* | Y (phase 115 test) |
| 22 | Data fabric import hub | [data_fabric_import_hub.dart — `DataFabricImportHub`](../../lib/features/dashboard/import/data_fabric_import_hub.dart#L17) | Dashboard import flow / push | Owner / data operator | Import and data mapping | MIXED | N* | N* | N* |

## Branch / Staff — 4

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 23 | Worker POS terminal | [worker_terminal_screen.dart — `WorkerTerminalScreen`](../../lib/features/retail/worker_terminal_screen.dart#L30) | WORKER tab 0; BOSS tab 4; ADMIN tab 4; supervisor tab 3 | Cashier / worker / manager | Sell, tender, shift actions | MIXED | N* | N* | Y (multiple `pos_*` tests) |
| 24 | Business operations | [business_operations_screen.dart — `BusinessOperationsScreen`](../../lib/features/operations/business_operations_screen.dart#L19) | Push from operations/dashboard | Owner / manager | Daily operations, staff and controls | MIXED | N* | N* | Y (operations/governance tests) |
| 25 | Catalog inventory | [catalog_inventory_screen.dart — `CatalogInventoryScreen`](../../lib/features/inventory/catalog_inventory_screen.dart#L19) | BOSS tab 1; ADMIN tab 2; supervisor tab 0 | Owner / stockkeeper / supervisor | Catalog and stock management | MIXED | N* | N* | Y (inventory/POS stock tests) |
| 26 | Personal workspace shell | [personal_workspace_shell.dart — `PersonalWorkspaceShell`](../../lib/features/personal/personal_workspace_shell.dart#L20) | Root when personal workspace active | Personal user | Personal finance/tasks/documents workspace | MIXED | N* | N* | Y (personal workspace tests) |

## Partner — 10

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 27 | External stakeholder portal sheet | [external_stakeholder_portal_sheet.dart — `ExternalStakeholderPortalSheet`](../../lib/widgets/external_stakeholder_portal_sheet.dart#L12) | Modal / portal launch | External partner / stakeholder | Scoped external access | MIXED / modal | N* | N* | N* |
| 28 | Partner hub | [partner_hub_screen.dart — `PartnerHubScreen`](../../lib/features/partners/partner_hub_screen.dart#L17) | Partner-session root / route guard target | Partner / rider | Jobs, wallet and profile hub | MIXED | N* | N* | Y (partner network tests) |
| 29 | Delivery company fleet | [delivery_company_fleet_screen.dart — `DeliveryCompanyFleetScreen`](../../lib/features/partners/delivery_company_fleet_screen.dart#L19) | Partner hub push | Delivery company operator | Fleet and job assignment | MIXED | N* | N* | Y (`phase6_7_delivery_company_and_rider_test`) |
| 30 | Post partner job sheet | [post_partner_job_sheet.dart — `PostPartnerJobSheet`](../../lib/features/partners/post_partner_job_sheet.dart#L11) | Modal from partner/company surface | Delivery company / operator | Create delivery job | MIXED / modal | N* | N* | Y (partner network tests) |
| 31 | Partner onboarding sheet | [partner_onboarding_sheet.dart — `PartnerOnboardingSheet`](../../lib/features/partners/partner_onboarding_sheet.dart#L15) | Modal from ecosystem | Prospective partner | Partner identity/onboarding | MIXED / modal | N* | N* | Y (KYC/onboarding tests) |
| 32 | Repair job ticket sheet | [repair_job_ticket_sheet.dart — `RepairJobTicketSheet`](../../lib/features/device_intelligence/widgets/repair_job_ticket_sheet.dart#L65) | Modal from device intelligence | Repair operator / device client | Repair ticket creation | MIXED / modal | N* | N* | Y (device intelligence tests) |
| 33 | B2B SLA licensing sheet | [b2b_sla_licensing_sheet.dart — `B2bSlaLicensingSheet`](../../lib/features/device_intelligence/widgets/b2b_sla_licensing_sheet.dart#L31) | Modal in device-intelligence workflow | Enterprise buyer / operator | SLA/license selection | MIXED / modal | N* | N* | N* |
| 34 | Supplier home | [supplier_home_screen.dart — `SupplierHomeScreen`](../../lib/features/supplier/supplier_home_screen.dart#L17) | SUPPLIER root / unauthorized route redirect | Supplier | Supplier order queue and account | MIXED | N* | N* | Y (`supplier_portal_e2e_test`) |
| 35 | Supplier order detail | [supplier_order_detail_screen.dart — `SupplierOrderDetailScreen`](../../lib/features/supplier/supplier_order_detail_screen.dart#L20) | SupplierHome push | Supplier | Order status and fulfillment | MIXED | N* | N* | Y (`supplier_order_tracking_test`) |
| 36 | Supplier audit export sheet | [supplier_audit_export_sheet.dart — `SupplierAuditExportSheet`](../../lib/features/operations/supplier_audit_export_sheet.dart#L11) | Modal from supplier operations | Owner / compliance operator | Export supplier audit history | MIXED / modal | N* | N* | Y (supplier expansion audit test) |

## Customer — 11

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 37 | Water billing | [water_billing_screen.dart — `WaterBillingScreen`](../../lib/features/water/water_billing_screen.dart#L11) | Water workspace push | Utility billing operator | Bills, payment recording and aging | MIXED | N* | N* | Y (water billing governance tests) |
| 38 | Water customer list | [water_customer_list_screen.dart — `WaterCustomerListScreen`](../../lib/features/water/water_customer_list_screen.dart#L15) | Water workspace / route push | Utility staff | Search customer accounts | MIXED | N* | N* | Y (registration/governance tests) |
| 39 | Water customer details | [water_customer_details_screen.dart — `WaterCustomerDetailsScreen`](../../lib/features/water/water_customer_details_screen.dart#L11) | Customer-list push | Utility staff | Account, meter and bill detail | MIXED | N* | N* | Y (water billing tests) |
| 40 | Water customer registration | [water_customer_registration_screen.dart — `WaterCustomerRegistrationScreen`](../../lib/features/water/water_customer_registration_screen.dart#L13) | Customer list / registration push | Utility staff | Enroll customer and connection | MIXED | N* | N* | Y (`water_customer_registration_test`) |
| 41 | Water repair tickets | [water_repair_tickets_screen.dart — `WaterRepairTicketsScreen`](../../lib/features/water/water_repair_tickets_screen.dart#L12) | Water workspace | Utility operator / field technician | Track service repairs | MIXED | N* | N* | Y (`water_w4a_repairs_test`) |
| 42 | Water meter scanner | [water_meter_scanner_screen.dart — `WaterMeterScannerScreen`](../../lib/features/water/water_meter_scanner_screen.dart#L11) | Customer / meter route push | Field meter reader | Scan meter identity/read | MIXED | N* | N* | Y (`water_w5_meter_scan_test`) |
| 43 | Water collector sheet | [water_collector_sheet_screen.dart — `WaterCollectorSheetScreen`](../../lib/features/water/water_collector_sheet_screen.dart#L12) | Water collection flow | Collector | Record collection route | MIXED / sheet | N* | N* | Y (`water_w4b_collector_sheet_test`) |
| 44 | POS receipts and customers sheet | [pos_receipts_customers_sheet.dart — `PosReceiptsAndCustomersSheet`](../../lib/features/retail/pos_receipts_customers_sheet.dart#L21) | POS / dashboard modal | Cashier / manager | Receipt lookup, customer operations | MIXED / sheet | N* | N* | Y (POS receipt tests) |
| 45 | Telecom counter sheet | [telecom_counter_sheet.dart — `TelecomCounterSheet`](../../lib/features/telecom_counter/telecom_counter_sheet.dart#L20) | POS modal | Telecom counter agent | Telecom products/counter transaction | MIXED / sheet | N* | N* | N* |
| 46 | Marketplace sheet | [tmg_marketplace_sheet.dart — `TmgMarketplaceSheet`](../../lib/widgets/tmg_marketplace_sheet.dart#L10) | BOSS tab 3; supervisor tab 2; modal entry | Business owner / buyer | Browse marketplace | MIXED / sheet | N* | N* | Y (marketplace listing/discovery tests) |
| 47 | Communications hub | [communications_hub_screen.dart — `CommunicationsHubScreen`](../../lib/features/communications/presentation/communications_hub_screen.dart#L13) | Push / communications entry | Owner, staff, customer-support agent | Conversations and communications | MIXED | N* | N* | Y (`communications_hub_widget_test`) |

## Super Admin / Enterprise — 15

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 48 | Enterprise SSO | [enterprise_sso_screen.dart — `EnterpriseSsoScreen`](../../lib/features/enterprise/enterprise_sso_screen.dart#L8) | Enterprise security push; no stable URI | Tenant admin | Configure enterprise sign-on | MIXED | N* | N* | Y (`enterprise_sso_test`) |
| 49 | Enterprise reporting hub | [enterprise_reporting_hub_screen.dart — `EnterpriseReportingHubScreen`](../../lib/features/enterprise/enterprise_reporting_hub_screen.dart#L12) | Reports/dashboard push | Owner / accountant / analyst | Reports and export | MIXED | N* | N* | Y (`enterprise_reporting_hub_test`) |
| 50 | Enterprise forecasting | [enterprise_forecasting_screen.dart — `EnterpriseForecastingScreen`](../../lib/features/enterprise/enterprise_forecasting_screen.dart#L11) | Reports/enterprise push | Owner / analyst | Forecast and scenario view | MIXED | N* | N* | Y (`enterprise_forecasting_test`) |
| 51 | Developer portal | [developer_portal_screen.dart — `DeveloperPortalScreen`](../../lib/features/enterprise/developer_portal_screen.dart#L14) | Behind `/developers` or `/developer-portal` gate | Authorized developer | API/sandbox/certification | MIXED | N* | N* | Y (developer portal/certification tests) |
| 52 | BOS enterprise workspace | [bos_enterprise_workspace_screen.dart — `BosEnterpriseWorkspaceScreen`](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L21) | Enterprise dashboard push | Enterprise owner/admin | Enterprise workspace overview | MIXED | N* | N* | Y (BOS/enterprise tests) |
| 53 | Scheduled executive digests | [scheduled_executive_digests_screen.dart — `ScheduledExecutiveDigestsScreen`](../../lib/features/enterprise/scheduled_executive_digests_screen.dart#L10) | Executive tools push | Owner / executive | Schedule reporting summaries | MIXED | N* | N* | Y (`scheduled_executive_digests_test`) |
| 54 | Audit compliance dashboard | [audit_compliance_dashboard_screen.dart — `AuditComplianceDashboardScreen`](../../lib/features/enterprise/audit_compliance_dashboard_screen.dart#L14) | Governance push | Owner / compliance officer | Audit/compliance overview | MIXED | N* | N* | Y (`audit_compliance_center_test`) |
| 55 | AI executive copilot | [ai_executive_copilot_screen.dart — `AiExecutiveCopilotScreen`](../../lib/features/enterprise/ai_executive_copilot_screen.dart#L9) | Executive tools push | Owner / executive | Executive AI insights | MIXED | N* | N* | Y (`ai_executive_copilot_test`) |
| 56 | Role delegation | [role_delegation_screen.dart — `RoleDelegationScreen`](../../lib/features/enterprise/role_delegation_screen.dart#L9) | Governance/people push | Tenant owner/admin | Grant scoped authority | MIXED | N* | N* | Y (`advanced_role_delegation_test`) |
| 57 | Release packaging | [release_packaging_screen.dart — `ReleasePackagingScreen`](../../lib/features/enterprise/release_packaging_screen.dart#L8) | Platform/developer tools push | Platform admin / release manager | Package/release control | MIXED | N* | N* | Y (`release_packaging_test`) |
| 58 | Multi-branch command center | [multi_branch_command_center_screen.dart — `MultiBranchCommandCenterScreen`](../../lib/features/enterprise/multi_branch_command_center_screen.dart#L11) | Governance/branch push | Owner / regional manager | Multi-branch oversight | MIXED | N* | N* | Y (`multi_branch_command_center_test`) |
| 59 | External API / webhooks | [external_api_webhooks_screen.dart — `ExternalApiWebhooksScreen`](../../lib/features/enterprise/external_api_webhooks_screen.dart#L9) | Developer/enterprise push | Tenant admin / developer | API and webhook configuration | MIXED | N* | N* | Y (`external_api_webhooks_test`) |
| 60 | Executive governance center | [executive_governance_center_screen.dart — `ExecutiveGovernanceCenterScreen`](../../lib/features/enterprise/executive_governance_center_screen.dart#L39) | Accountant default tab 0; governance push | Owner / accountant / approver | Governance and finance sections | MIXED | N* | N* | Y (`executive_governance_center_test`) |
| 61 | TMG ecosystem hub | [tmg_ecosystem_hub_screen.dart — `TmgEcosystemHubScreen`](../../lib/features/ecosystem/tmg_ecosystem_hub_screen.dart#L15) | Root when ecosystem section selected | Visitor / customer / partner | Product/ecosystem destinations | MIXED | N* | N* | Y (ecosystem marketplace tests) |
| 62 | Billing center | [billing_center_screen.dart — `BillingCenterScreen`](../../lib/features/platform_v2/presentation/billing_center_screen.dart#L11) | Settings/platform billing push | Owner / platform admin | Plan, payment and invoice operations | MIXED | N* | N* | Y (pricing/billing governance tests) |

## Sector modules — 11

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 63 | Trade workspace | [trade_workspace_screen.dart — `TradeWorkspaceScreen`](../../lib/features/sectors/trade_workspace_screen.dart#L8) | Industry module launch | Retail / wholesale operator | Trade-specific sales/operations | MIXED | N* | N* | Y (trade/industry tests) |
| 64 | Service workspace | [service_workspace_screen.dart — `ServiceWorkspaceScreen`](../../lib/features/sectors/service_workspace_screen.dart#L8) | Industry module launch | Service-business owner/staff | Jobs, services and commissions | MIXED | N* | N* | Y (`service_kpi_engine_test`, service model tests) |
| 65 | School workspace | [school_workspace_screen.dart — `SchoolWorkspaceScreen`](../../lib/features/sectors/school_workspace_screen.dart#L8) | Industry module launch | School owner / bursar | Students, fees and parent balances | MIXED | N* | N* | Y (`school_*` tests) |
| 66 | Restaurant workspace | [restaurant_workspace_screen.dart — `RestaurantWorkspaceScreen`](../../lib/features/sectors/restaurant_workspace_screen.dart#L7) | Industry module launch | Restaurant owner / cashier | Orders/menu workflow | MIXED | N* | N* | Y (`restaurant_*` tests) |
| 67 | Pharmacy workspace | [pharmacy_workspace_screen.dart — `PharmacyWorkspaceScreen`](../../lib/features/sectors/pharmacy_workspace_screen.dart#L7) | Industry module launch | Pharmacist / dispenser | Medicine inventory and prescription workflow | MIXED | N* | N* | Y (`pharmacy_*` tests) |
| 68 | Logistics workspace | [logistics_workspace_screen.dart — `LogisticsWorkspaceScreen`](../../lib/features/sectors/logistics_workspace_screen.dart#L8) | Industry module launch | Dispatcher / fleet operator | Trips, costs and logistics | MIXED | N* | N* | Y (`logistics_*` tests) |
| 69 | Industry modules hub | [industry_modules_screen.dart — `IndustryModulesScreen`](../../lib/features/sectors/industry_modules_screen.dart#L14) | Industry / sector entry | Owner / sector staff | Shared industry selector and views | MIXED | N* | N* | Y (industry migration and module tests) |
| 70 | Fuel workspace | [fuel_workspace_screen.dart — `FuelWorkspaceScreen`](../../lib/features/sectors/fuel_workspace_screen.dart#L7) | Industry module launch | Fuel operator / owner | Pump, tank and shift controls | MIXED | N* | N* | Y (`fuel_*` tests) |
| 71 | Agriculture workspace | [agriculture_workspace_screen.dart — `AgricultureWorkspaceScreen`](../../lib/features/sectors/agriculture_workspace_screen.dart#L7) | Industry module launch | Farm / produce operator | Farm, yield and produce flow | MIXED | N* | N* | Y (`agriculture_kpi_engine_test`) |
| 72 | SACCO management | [sacco_management_screen.dart — `SaccoManagementScreen`](../../lib/features/sacco/sacco_management_screen.dart#L15) | Industry module launch | SACCO officer / treasurer | Member, savings and lending | MIXED | N* | N* | Y (`sacco_*` tests) |
| 73 | Rental management | [rental_management_screen.dart — `RentalManagementScreen`](../../lib/features/rentals/rental_management_screen.dart#L20) | Industry module launch | Property manager | Units, leases and rent | MIXED | N* | N* | Y (`rental_*` tests) |

Water is a configured sector and its seven workflow surfaces are listed in Customer above to avoid splitting one operational group; they remain water-operator screens, not customer self-service pages. The 13 configured `BusinessType` values are listed in [00_TMG_WORLD_CLASS_AUDIT.md](./00_TMG_WORLD_CLASS_AUDIT.md).

## Settings — 4

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 74 | Data management | [data_management_screen.dart — `DataManagementScreen`](../../lib/features/settings/data_management_screen.dart#L29) | Settings push | Owner / data admin | Backup, import/export and local data controls | MIXED | N* | N* | Y (backup/persistence tests) |
| 75 | Business audit history | [business_audit_history_screen.dart — `BusinessAuditHistoryScreen`](../../lib/features/settings/business_audit_history_screen.dart#L12) | Settings/governance push | Owner / accountant | Business audit timeline | MIXED | N* | N* | Y (audit tests) |
| 76 | Boss profile editor | [boss_profile_editor_screen.dart — `BossProfileEditorScreen`](../../lib/features/settings/boss_profile_editor_screen.dart#L13) | Settings push | Owner | Edit profile/business identity | MIXED | N* | N* | Y (`boss_profile_editor_test`) |
| 77 | Role settings sheet | [tmg_role_settings_sheet.dart — `TmgRoleSettingsSheet`](../../lib/widgets/tmg_role_settings_sheet.dart#L21) | Top-bar settings sheet | Signed-in tenant user | Role, language and app settings | MIXED / sheet | N* | N* | Y (`tmg_role_settings_validation_test`) |

## Shared dialogs / sheets / utilities — 13

| # | Screen/component | File / class evidence | Route | Who uses it | Purpose | Status | Loading/empty/error/offline | Responsive | Tests |
|---:|---|---|---|---|---|---|---|---|---|
| 78 | AI center | [tmg_ai_center_screen.dart — `TmgAiCenterScreen`](../../lib/features/ai_center/presentation/tmg_ai_center_screen.dart#L24) | BOSS tab 2; ADMIN tab 3; supervisor tab 1; worker tab 1; accountant tab 2 | Permission/plan-authorized users | AI documents, generation and audit | MIXED | N* | N* | Y (AI center test family) |
| 79 | AI copilot sheet | [tmg_ai_copilot_sheet.dart — `TmgAiCopilotSheet`](../../lib/widgets/tmg_ai_copilot_sheet.dart#L42) | Top bar / dashboard modal | Authorized user | Ask business copilot | MIXED / sheet | N* | N* | Y (copilot tests) |
| 80 | Document vault | [tmg_document_vault_screen.dart — `TmgDocumentVaultScreen`](../../lib/features/vault/tmg_document_vault_screen.dart#L19) | AI/documents/enterprise push | Owner / document user | Governed document library | MIXED | N* | N* | Y (`p6_3_and_6_4_vault_ux_and_threads_test`) |
| 81 | Document detail | [enterprise_document_detail_screen.dart — `EnterpriseDocumentDetailScreen`](../../lib/features/vault/widgets/enterprise_document_detail_screen.dart#L180) | Vault row/object push | Authorized document user | View document identity/content/history | MIXED | N* | N* | Y (document isolation/center tests) |
| 82 | Share document dialog | [enterprise_document_detail_screen.dart — `ShareDocumentDialog`](../../lib/features/vault/widgets/enterprise_document_detail_screen.dart#L66) | Modal from document detail | Document owner/editor | Share with scoped users | MIXED / dialog | N* | N* | Y (document permissions tests) |
| 83 | Document review governance sheet | [document_review_governance_sheet.dart — `DocumentReviewGovernanceSheet`](../../lib/features/vault/widgets/document_review_governance_sheet.dart#L11) | Modal from vault/detail | Reviewer / approver | Review and approve governed document | MIXED / sheet | N* | N* | Y (document approval tests) |
| 84 | Barcode scanner sheet | [barcode_scanner_sheet.dart — `BarcodeScannerSheet`](../../lib/widgets/barcode_scanner_sheet.dart#L8) | Modal from POS/catalog | Cashier / stockkeeper | Scan item code | MIXED / sheet | N* | N* | Y (barcode/inventory tests) |
| 85 | Country/phone picker dialog | [country_phone_field.dart — `_EnterpriseCountryPickerDialog`](../../lib/widgets/country_phone_field.dart#L25) | Input dialog | Any user entering phone/country | Choose dial code/country | MIXED / dialog | N* | N* | Y (country profile tests) |
| 86 | Unified agenda sheet | [unified_agenda_sheet.dart — `UnifiedAgendaSheet`](../../lib/features/unified_agenda/presentation/unified_agenda_sheet.dart#L12) | Workspace modal | Owner / staff | Tasks and calendar events | MIXED / sheet | N* | N* | Y (agenda engine tests) |
| 87 | Enterprise phase 6 sheet | [enterprise_phase6_sheet.dart — `EnterprisePhase6Sheet`](../../lib/widgets/enterprise_phase6_sheet.dart#L12) | Dashboard/enterprise modal | Owner / admin | Enterprise workflow shortcuts | MIXED / sheet | N* | N* | Y (phase 6 tests) |
| 88 | TMG notification center | [tmg_notification_center.dart — `TmgNotificationCenter`](../../lib/widgets/tmg_notification_center.dart#L7) | Shared notification affordance | Signed-in user | Notifications list/center | MIXED / shared widget | N* | N* | Y (notification test family) |
| 89 | Demo workspace banner | [demo_workspace_banner.dart — `DemoWorkspaceBanner`](../../lib/widgets/demo_workspace_banner.dart#L6) | Conditional shell banner | Demo-session user | Label demo data and mode | MIXED / embedded banner | N* | N* | Y (demo/personal empty-state tests) |
| 90 | Enterprise page header | [tmg_components.dart — `TmgEnterprisePageHeader`](../../lib/core/theme/tmg_components.dart#L345) | Shared component | Any page using enterprise shell | Page title/context/actions header | MIXED / shared component | N* | N* | Y (design-system tests) |

## Other modal invocation inventory

The invocation-site index below makes every matched dialog/sheet call auditable; it does not pretend repeated calls are unique modal designs. The regex found 148 `showDialog` and 60 `showModalBottomSheet` invocations; it did not count constructor-like occurrences without a call parenthesis. Largest clusters include PersonalWorkspaceShell (12), WorkerTerminalScreen (12), AuthGateScreen (10), AppLockEntryScreen (7), DeliveryCompanyFleetScreen (7), Platform marketplace growth (6), and several five-invocation files including AdminPanel, Inventory, Settings data management and business operations. Treat the enclosing type as call-site context; read the linked source line and surrounding method to determine the exact purpose/state/role. When migrating modal semantics, assign unique design IDs to distinct UX patterns rather than counting repeated invocations as new designs.

## Missing distinct surfaces / merge candidates

### Not found as a distinct first-class surface (MISSING or embedded-only)

- Customer self-service account/order/receipt/support portal (customer-facing accounts in current scan appear as internal receipt/customer UI).
- Dedicated team directory, staff invitation, access/branch assignment and shift roster workspace (some of these are cards or embedded business operations).
- Dedicated first-class orders, returns, payment/reconciliation, payouts, procurement/receiving, payroll, support/help and saved reports surfaces; related services/cards/models exist, but no named cohesive surface is in this inventory.
- **Partially implemented by Phase 0:** a business switcher, navigation-only command palette and notification-center entry now exist; safe branch switching, global resource search and a dedicated notification inbox route remain missing.
- **Partially addressed by Phase 0:** reusable empty, permission-denied and offline recovery states exist in the shared shell; module-specific states and screen integration are not yet certified.

### Consolidation candidates

- **Auth and app-lock**: preserve separate first-time/cloud identity and returning local unlock jobs, but move both into one session-state machine so registration/recovery text and permission gates do not diverge.
- **Dashboard cards vs destinations**: convert the many `enterprise_*_card.dart` entries into curated widgets on dashboards; use one navigation destination per capability.
- **IndustryModulesScreen and sector workspaces**: keep the common shell and split domain-specific workflows; avoid a generic selector that duplicates pharmacy/school/restaurant UI.
- **Partner, supplier and customer marketplace flows**: share object/queue primitives but keep distinct identity, KYC, permissions and privacy boundaries.
- **Audit surfaces**: distinguish append-only event log from compliance dashboard; link, do not show competing “audit” lists.
- **Document vault/detail/review/share**: keep one object page and role-scoped actions; make review/share contextual rather than nested full-screen substitutes.

## Invocation-site index

This call-site index is separate from the 90 named UI candidates above. Each row points to one matched invocation; repeated invocations can implement the same visual design. The caller column is the nearest preceding class declaration in that Dart file, not a proven route or role.

| Site | Surface | Source | Nearest enclosing class |
|---:|---|---|---|
| M001 | Dialog (`showDialog`) | [features/admin/admin_panel_screen.dart:L1347](../../lib/features/admin/admin_panel_screen.dart#L1347) | `_TmgAdminPanelScreenState` |
| M002 | Dialog (`showDialog`) | [features/admin/admin_panel_screen.dart:L1416](../../lib/features/admin/admin_panel_screen.dart#L1416) | `_TmgAdminPanelScreenState` |
| M003 | Dialog (`showDialog`) | [features/admin/admin_panel_screen.dart:L1728](../../lib/features/admin/admin_panel_screen.dart#L1728) | `_TmgAdminPanelScreenState` |
| M004 | Bottom sheet (`showModalBottomSheet`) | [features/admin/admin_panel_screen.dart:L1847](../../lib/features/admin/admin_panel_screen.dart#L1847) | `_TmgAdminPanelScreenState` |
| M005 | Dialog (`showDialog`) | [features/admin/admin_panel_screen.dart:L1953](../../lib/features/admin/admin_panel_screen.dart#L1953) | `_TmgAdminPanelScreenState` |
| M006 | Bottom sheet (`showModalBottomSheet`) | [features/ai_center/presentation/widgets/document_editor_sheet.dart:L37](../../lib/features/ai_center/presentation/widgets/document_editor_sheet.dart#L37) | `—` |
| M007 | Dialog (`showDialog`) | [features/ai_center/presentation/widgets/document_editor_sheet.dart:L230](../../lib/features/ai_center/presentation/widgets/document_editor_sheet.dart#L230) | `_EnterpriseQuillEditorModalState` |
| M008 | Dialog (`showDialog`) | [features/ai_center/presentation/widgets/share_dialog.dart:L18](../../lib/features/ai_center/presentation/widgets/share_dialog.dart#L18) | `—` |
| M009 | Dialog (`showDialog`) | [features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart:L59](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart#L59) | `_MarketingFoldersTabState` |
| M010 | Dialog (`showDialog`) | [features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart:L142](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart#L142) | `_MarketingFoldersTabState` |
| M011 | Dialog (`showDialog`) | [features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart:L236](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart#L236) | `_MarketingFoldersTabState` |
| M012 | Dialog (`showDialog`) | [features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart:L287](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart#L287) | `_MarketingFoldersTabState` |
| M013 | Dialog (`showDialog`) | [features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart:L321](../../lib/features/ai_marketing_studio/presentation/widgets/marketing_folders_tab.dart#L321) | `_MarketingFoldersTabState` |
| M014 | Bottom sheet (`showModalBottomSheet`) | [features/authentication/app_lock_entry_screen.dart:L804](../../lib/features/authentication/app_lock_entry_screen.dart#L804) | `_TmgAppLockEntryScreenState` |
| M015 | Bottom sheet (`showModalBottomSheet`) | [features/authentication/app_lock_entry_screen.dart:L901](../../lib/features/authentication/app_lock_entry_screen.dart#L901) | `_TmgAppLockEntryScreenState` |
| M016 | Bottom sheet (`showModalBottomSheet`) | [features/authentication/app_lock_entry_screen.dart:L934](../../lib/features/authentication/app_lock_entry_screen.dart#L934) | `_TmgAppLockEntryScreenState` |
| M017 | Dialog (`showDialog`) | [features/authentication/app_lock_entry_screen.dart:L1072](../../lib/features/authentication/app_lock_entry_screen.dart#L1072) | `_TmgAppLockEntryScreenState` |
| M018 | Dialog (`showDialog`) | [features/authentication/app_lock_entry_screen.dart:L1099](../../lib/features/authentication/app_lock_entry_screen.dart#L1099) | `_TmgAppLockEntryScreenState` |
| M019 | Dialog (`showDialog`) | [features/authentication/app_lock_entry_screen.dart:L1599](../../lib/features/authentication/app_lock_entry_screen.dart#L1599) | `_TmgAppLockEntryScreenState` |
| M020 | Bottom sheet (`showModalBottomSheet`) | [features/authentication/app_lock_entry_screen.dart:L2296](../../lib/features/authentication/app_lock_entry_screen.dart#L2296) | `_TmgAppLockEntryScreenState` |
| M021 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L157](../../lib/features/authentication/auth_gate_screen.dart#L157) | `_TmgAuthGateScreenState` |
| M022 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L298](../../lib/features/authentication/auth_gate_screen.dart#L298) | `_TmgAuthGateScreenState` |
| M023 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L510](../../lib/features/authentication/auth_gate_screen.dart#L510) | `_TmgAuthGateScreenState` |
| M024 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L603](../../lib/features/authentication/auth_gate_screen.dart#L603) | `_TmgAuthGateScreenState` |
| M025 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L647](../../lib/features/authentication/auth_gate_screen.dart#L647) | `_TmgAuthGateScreenState` |
| M026 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L676](../../lib/features/authentication/auth_gate_screen.dart#L676) | `_TmgAuthGateScreenState` |
| M027 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L765](../../lib/features/authentication/auth_gate_screen.dart#L765) | `_TmgAuthGateScreenState` |
| M028 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L900](../../lib/features/authentication/auth_gate_screen.dart#L900) | `_TmgAuthGateScreenState` |
| M029 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L1042](../../lib/features/authentication/auth_gate_screen.dart#L1042) | `_TmgAuthGateScreenState` |
| M030 | Dialog (`showDialog`) | [features/authentication/auth_gate_screen.dart:L1660](../../lib/features/authentication/auth_gate_screen.dart#L1660) | `_TmgAuthGateScreenState` |
| M031 | Bottom sheet (`showModalBottomSheet`) | [features/authentication/landing/unified_landing_sections.dart:L281](../../lib/features/authentication/landing/unified_landing_sections.dart#L281) | `UnifiedTopNavBar` |
| M032 | Dialog (`showDialog`) | [features/authentication/verified_email_identity_dialog.dart:L14](../../lib/features/authentication/verified_email_identity_dialog.dart#L14) | `—` |
| M033 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_screen.dart:L381](../../lib/features/dashboard/boss_dashboard_screen.dart#L381) | `_BossDashboardScreenState` |
| M034 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_screen.dart:L1704](../../lib/features/dashboard/boss_dashboard_screen.dart#L1704) | `_BossDashboardScreenState` |
| M035 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_screen.dart:L1901](../../lib/features/dashboard/boss_dashboard_screen.dart#L1901) | `_BossDashboardScreenState` |
| M036 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_screen.dart:L2196](../../lib/features/dashboard/boss_dashboard_screen.dart#L2196) | `_BossDashboardScreenState` |
| M037 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_sections.dart:L11](../../lib/features/dashboard/boss_dashboard_sections.dart#L11) | `—` |
| M038 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_sections.dart:L107](../../lib/features/dashboard/boss_dashboard_sections.dart#L107) | `—` |
| M039 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_sections.dart:L297](../../lib/features/dashboard/boss_dashboard_sections.dart#L297) | `—` |
| M040 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_sections.dart:L359](../../lib/features/dashboard/boss_dashboard_sections.dart#L359) | `—` |
| M041 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_sections.dart:L488](../../lib/features/dashboard/boss_dashboard_sections.dart#L488) | `—` |
| M042 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_sections.dart:L639](../../lib/features/dashboard/boss_dashboard_sections.dart#L639) | `—` |
| M043 | Bottom sheet (`showModalBottomSheet`) | [features/dashboard/boss_dashboard_sections.dart:L906](../../lib/features/dashboard/boss_dashboard_sections.dart#L906) | `—` |
| M044 | Dialog (`showDialog`) | [features/dashboard/boss_dashboard_sections.dart:L1262](../../lib/features/dashboard/boss_dashboard_sections.dart#L1262) | `—` |
| M045 | Dialog (`showDialog`) | [features/dashboard/widgets/boss_language_and_scorecard_console.dart:L654](../../lib/features/dashboard/widgets/boss_language_and_scorecard_console.dart#L654) | `_BossLanguageAndScorecardConsoleState` |
| M046 | Dialog (`showDialog`) | [features/dashboard/widgets/enterprise_document_center_card.dart:L57](../../lib/features/dashboard/widgets/enterprise_document_center_card.dart#L57) | `_EnterpriseDocumentCenterCardState` |
| M047 | Dialog (`showDialog`) | [features/dashboard/widgets/enterprise_document_center_card.dart:L166](../../lib/features/dashboard/widgets/enterprise_document_center_card.dart#L166) | `_EnterpriseDocumentCenterCardState` |
| M048 | Dialog (`showDialog`) | [features/dashboard/widgets/enterprise_tasks_approvals_card.dart:L41](../../lib/features/dashboard/widgets/enterprise_tasks_approvals_card.dart#L41) | `_EnterpriseTasksApprovalsCardState` |
| M049 | Dialog (`showDialog`) | [features/dashboard/widgets/enterprise_tasks_approvals_card.dart:L203](../../lib/features/dashboard/widgets/enterprise_tasks_approvals_card.dart#L203) | `_EnterpriseTasksApprovalsCardState` |
| M050 | Bottom sheet (`showModalBottomSheet`) | [features/device_intelligence/presentation/device_intelligence_admin_tab.dart:L315](../../lib/features/device_intelligence/presentation/device_intelligence_admin_tab.dart#L315) | `_DeviceIntelligenceAdminTabState` |
| M051 | Bottom sheet (`showModalBottomSheet`) | [features/device_intelligence/presentation/device_intelligence_admin_tab.dart:L337](../../lib/features/device_intelligence/presentation/device_intelligence_admin_tab.dart#L337) | `_DeviceIntelligenceAdminTabState` |
| M052 | Dialog (`showDialog`) | [features/device_intelligence/presentation/device_intelligence_admin_tab.dart:L1213](../../lib/features/device_intelligence/presentation/device_intelligence_admin_tab.dart#L1213) | `_DeviceIntelligenceAdminTabState` |
| M053 | Dialog (`showDialog`) | [features/enterprise/audit_compliance_dashboard_screen.dart:L66](../../lib/features/enterprise/audit_compliance_dashboard_screen.dart#L66) | `_AuditComplianceDashboardScreenState` |
| M054 | Dialog (`showDialog`) | [features/enterprise/bos_enterprise_workspace_screen.dart:L114](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L114) | `_BosEnterpriseWorkspaceScreenState` |
| M055 | Dialog (`showDialog`) | [features/enterprise/bos_enterprise_workspace_screen.dart:L604](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L604) | `_BosEnterpriseWorkspaceScreenState` |
| M056 | Dialog (`showDialog`) | [features/enterprise/bos_enterprise_workspace_screen.dart:L713](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L713) | `_BosEnterpriseWorkspaceScreenState` |
| M057 | Dialog (`showDialog`) | [features/enterprise/bos_enterprise_workspace_screen.dart:L914](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L914) | `_BosEnterpriseWorkspaceScreenState` |
| M058 | Dialog (`showDialog`) | [features/enterprise/bos_enterprise_workspace_screen.dart:L1022](../../lib/features/enterprise/bos_enterprise_workspace_screen.dart#L1022) | `_BosEnterpriseWorkspaceScreenState` |
| M059 | Dialog (`showDialog`) | [features/enterprise/developer_portal_screen.dart:L39](../../lib/features/enterprise/developer_portal_screen.dart#L39) | `_DeveloperPortalScreenState` |
| M060 | Dialog (`showDialog`) | [features/enterprise/developer_portal_screen.dart:L166](../../lib/features/enterprise/developer_portal_screen.dart#L166) | `_DeveloperPortalScreenState` |
| M061 | Dialog (`showDialog`) | [features/enterprise/multi_branch_command_center_screen.dart:L241](../../lib/features/enterprise/multi_branch_command_center_screen.dart#L241) | `_MultiBranchCommandCenterScreenState` |
| M062 | Bottom sheet (`showModalBottomSheet`) | [features/inventory/catalog_inventory_screen.dart:L230](../../lib/features/inventory/catalog_inventory_screen.dart#L230) | `_CatalogInventoryScreenState` |
| M063 | Dialog (`showDialog`) | [features/inventory/catalog_inventory_screen.dart:L699](../../lib/features/inventory/catalog_inventory_screen.dart#L699) | `_CatalogInventoryScreenState` |
| M064 | Dialog (`showDialog`) | [features/inventory/catalog_inventory_screen.dart:L827](../../lib/features/inventory/catalog_inventory_screen.dart#L827) | `_CatalogInventoryScreenState` |
| M065 | Dialog (`showDialog`) | [features/inventory/catalog_inventory_screen.dart:L968](../../lib/features/inventory/catalog_inventory_screen.dart#L968) | `_CatalogInventoryScreenState` |
| M066 | Bottom sheet (`showModalBottomSheet`) | [features/inventory/catalog_inventory_screen.dart:L1245](../../lib/features/inventory/catalog_inventory_screen.dart#L1245) | `_CatalogInventoryScreenState` |
| M067 | Dialog (`showDialog`) | [features/onboarding/first_run_wizard_sheet.dart:L37](../../lib/features/onboarding/first_run_wizard_sheet.dart#L37) | `FirstRunOnboardingWizard` |
| M068 | Dialog (`showDialog`) | [features/operations/business_operations_screen.dart:L212](../../lib/features/operations/business_operations_screen.dart#L212) | `_BusinessOperationsScreenState` |
| M069 | Dialog (`showDialog`) | [features/operations/business_operations_screen.dart:L611](../../lib/features/operations/business_operations_screen.dart#L611) | `_BusinessOperationsScreenState` |
| M070 | Dialog (`showDialog`) | [features/operations/business_operations_screen.dart:L756](../../lib/features/operations/business_operations_screen.dart#L756) | `_BusinessOperationsScreenState` |
| M071 | Dialog (`showDialog`) | [features/operations/business_operations_screen.dart:L828](../../lib/features/operations/business_operations_screen.dart#L828) | `_BusinessOperationsScreenState` |
| M072 | Dialog (`showDialog`) | [features/operations/business_operations_screen.dart:L943](../../lib/features/operations/business_operations_screen.dart#L943) | `_BusinessOperationsScreenState` |
| M073 | Bottom sheet (`showModalBottomSheet`) | [features/operations/supplier_orders_view.dart:L209](../../lib/features/operations/supplier_orders_view.dart#L209) | `_SupplierOrdersViewState` |
| M074 | Bottom sheet (`showModalBottomSheet`) | [features/operations/supplier_orders_view.dart:L687](../../lib/features/operations/supplier_orders_view.dart#L687) | `_SupplierOrdersViewState` |
| M075 | Bottom sheet (`showModalBottomSheet`) | [features/operations/supplier_orders_view.dart:L1324](../../lib/features/operations/supplier_orders_view.dart#L1324) | `_SupplierOrdersViewState` |
| M076 | Dialog (`showDialog`) | [features/operations/supplier_orders_view.dart:L1588](../../lib/features/operations/supplier_orders_view.dart#L1588) | `_SupplierOrdersViewState` |
| M077 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L70](../../lib/features/partners/delivery_company_fleet_screen.dart#L70) | `_DeliveryCompanyFleetScreenState` |
| M078 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L198](../../lib/features/partners/delivery_company_fleet_screen.dart#L198) | `_DeliveryCompanyFleetScreenState` |
| M079 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L274](../../lib/features/partners/delivery_company_fleet_screen.dart#L274) | `_DeliveryCompanyFleetScreenState` |
| M080 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L353](../../lib/features/partners/delivery_company_fleet_screen.dart#L353) | `_DeliveryCompanyFleetScreenState` |
| M081 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L441](../../lib/features/partners/delivery_company_fleet_screen.dart#L441) | `_DeliveryCompanyFleetScreenState` |
| M082 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L545](../../lib/features/partners/delivery_company_fleet_screen.dart#L545) | `_DeliveryCompanyFleetScreenState` |
| M083 | Dialog (`showDialog`) | [features/partners/delivery_company_fleet_screen.dart:L606](../../lib/features/partners/delivery_company_fleet_screen.dart#L606) | `_DeliveryCompanyFleetScreenState` |
| M084 | Dialog (`showDialog`) | [features/partners/partner_admin_oversight_card.dart:L662](../../lib/features/partners/partner_admin_oversight_card.dart#L662) | `PartnerAdminOversightCard` |
| M085 | Dialog (`showDialog`) | [features/partners/partner_hub_screen.dart:L54](../../lib/features/partners/partner_hub_screen.dart#L54) | `_PartnerHubScreenState` |
| M086 | Bottom sheet (`showModalBottomSheet`) | [features/partners/partner_realtime_alert_overlay.dart:L190](../../lib/features/partners/partner_realtime_alert_overlay.dart#L190) | `_PartnerRealtimeAlertOverlayState` |
| M087 | Bottom sheet (`showModalBottomSheet`) | [features/personal/personal_workspace_shell.dart:L118](../../lib/features/personal/personal_workspace_shell.dart#L118) | `_PersonalWorkspaceShellState` |
| M088 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L834](../../lib/features/personal/personal_workspace_shell.dart#L834) | `_PersonalWorkspaceShellState` |
| M089 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1245](../../lib/features/personal/personal_workspace_shell.dart#L1245) | `_PersonalWorkspaceShellState` |
| M090 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1309](../../lib/features/personal/personal_workspace_shell.dart#L1309) | `_PersonalWorkspaceShellState` |
| M091 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1387](../../lib/features/personal/personal_workspace_shell.dart#L1387) | `_PersonalWorkspaceShellState` |
| M092 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1442](../../lib/features/personal/personal_workspace_shell.dart#L1442) | `_PersonalWorkspaceShellState` |
| M093 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1506](../../lib/features/personal/personal_workspace_shell.dart#L1506) | `_PersonalWorkspaceShellState` |
| M094 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1571](../../lib/features/personal/personal_workspace_shell.dart#L1571) | `_PersonalWorkspaceShellState` |
| M095 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1664](../../lib/features/personal/personal_workspace_shell.dart#L1664) | `_PersonalWorkspaceShellState` |
| M096 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1737](../../lib/features/personal/personal_workspace_shell.dart#L1737) | `_PersonalWorkspaceShellState` |
| M097 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1815](../../lib/features/personal/personal_workspace_shell.dart#L1815) | `_PersonalWorkspaceShellState` |
| M098 | Dialog (`showDialog`) | [features/personal/personal_workspace_shell.dart:L1887](../../lib/features/personal/personal_workspace_shell.dart#L1887) | `_PersonalWorkspaceShellState` |
| M099 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/admin_executive_quick_hub_card.dart:L49](../../lib/features/platform_v2/presentation/admin_executive_quick_hub_card.dart#L49) | `AdminExecutiveQuickHubCard` |
| M100 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/admin_executive_quick_hub_card.dart:L115](../../lib/features/platform_v2/presentation/admin_executive_quick_hub_card.dart#L115) | `AdminExecutiveQuickHubCard` |
| M101 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/executive_quick_hub_card.dart:L36](../../lib/features/platform_v2/presentation/executive_quick_hub_card.dart#L36) | `ExecutiveQuickHubCard` |
| M102 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/executive_quick_hub_card.dart:L124](../../lib/features/platform_v2/presentation/executive_quick_hub_card.dart#L124) | `ExecutiveQuickHubCard` |
| M103 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L926](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L926) | `_P3MarketplaceGrowthTabState` |
| M104 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L1359](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L1359) | `_P3MarketplaceGrowthTabState` |
| M105 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L1995](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L1995) | `_P3MarketplaceGrowthTabState` |
| M106 | Bottom sheet (`showModalBottomSheet`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L2270](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L2270) | `_P3MarketplaceGrowthTabState` |
| M107 | Dialog (`showDialog`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L2594](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L2594) | `_P3MarketplaceGrowthTabState` |
| M108 | Dialog (`showDialog`) | [features/platform_v2/presentation/p3_marketplace_growth_tab.dart:L3325](../../lib/features/platform_v2/presentation/p3_marketplace_growth_tab.dart#L3325) | `_P3MarketplaceGrowthTabState` |
| M109 | Dialog (`showDialog`) | [features/platform_v2/presentation/platform_v2_admin_tab.dart:L51](../../lib/features/platform_v2/presentation/platform_v2_admin_tab.dart#L51) | `_PlatformV2AdminTabState` |
| M110 | Dialog (`showDialog`) | [features/platform_v2/presentation/platform_v2_admin_tab.dart:L624](../../lib/features/platform_v2/presentation/platform_v2_admin_tab.dart#L624) | `_PlatformV2AdminTabState` |
| M111 | Dialog (`showDialog`) | [features/platform_v2/presentation/platform_v2_admin_tab.dart:L868](../../lib/features/platform_v2/presentation/platform_v2_admin_tab.dart#L868) | `_PlatformV2AdminTabState` |
| M112 | Dialog (`showDialog`) | [features/platform_v2/presentation/platform_v2_admin_tab.dart:L972](../../lib/features/platform_v2/presentation/platform_v2_admin_tab.dart#L972) | `_PlatformV2AdminTabState` |
| M113 | Dialog (`showDialog`) | [features/platform_v2/presentation/subscription_upgrade_dialog.dart:L54](../../lib/features/platform_v2/presentation/subscription_upgrade_dialog.dart#L54) | `—` |
| M114 | Dialog (`showDialog`) | [features/rentals/rental_management_screen.dart:L376](../../lib/features/rentals/rental_management_screen.dart#L376) | `_RentalManagementScreenState` |
| M115 | Dialog (`showDialog`) | [features/rentals/rental_management_screen.dart:L488](../../lib/features/rentals/rental_management_screen.dart#L488) | `_RentalManagementScreenState` |
| M116 | Dialog (`showDialog`) | [features/retail/pos_receipts_customers_sheet.dart:L74](../../lib/features/retail/pos_receipts_customers_sheet.dart#L74) | `_PosReceiptsAndCustomersSheetState` |
| M117 | Dialog (`showDialog`) | [features/retail/pos_receipts_customers_sheet.dart:L223](../../lib/features/retail/pos_receipts_customers_sheet.dart#L223) | `_PosReceiptsAndCustomersSheetState` |
| M118 | Dialog (`showDialog`) | [features/retail/pos_receipts_customers_sheet.dart:L369](../../lib/features/retail/pos_receipts_customers_sheet.dart#L369) | `_PosReceiptsAndCustomersSheetState` |
| M119 | Dialog (`showDialog`) | [features/retail/pos_receipts_customers_sheet.dart:L594](../../lib/features/retail/pos_receipts_customers_sheet.dart#L594) | `_PosReceiptsAndCustomersSheetState` |
| M120 | Dialog (`showDialog`) | [features/retail/pos_receipts_customers_sheet.dart:L973](../../lib/features/retail/pos_receipts_customers_sheet.dart#L973) | `_PosReceiptsAndCustomersSheetState` |
| M121 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L137](../../lib/features/retail/worker_terminal_screen.dart#L137) | `_WorkerTerminalScreenState` |
| M122 | Bottom sheet (`showModalBottomSheet`) | [features/retail/worker_terminal_screen.dart:L530](../../lib/features/retail/worker_terminal_screen.dart#L530) | `_WorkerTerminalScreenState` |
| M123 | Bottom sheet (`showModalBottomSheet`) | [features/retail/worker_terminal_screen.dart:L551](../../lib/features/retail/worker_terminal_screen.dart#L551) | `_WorkerTerminalScreenState` |
| M124 | Bottom sheet (`showModalBottomSheet`) | [features/retail/worker_terminal_screen.dart:L570](../../lib/features/retail/worker_terminal_screen.dart#L570) | `_WorkerTerminalScreenState` |
| M125 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L593](../../lib/features/retail/worker_terminal_screen.dart#L593) | `_WorkerTerminalScreenState` |
| M126 | Bottom sheet (`showModalBottomSheet`) | [features/retail/worker_terminal_screen.dart:L696](../../lib/features/retail/worker_terminal_screen.dart#L696) | `_WorkerTerminalScreenState` |
| M127 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L1139](../../lib/features/retail/worker_terminal_screen.dart#L1139) | `_WorkerTerminalScreenState` |
| M128 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L1513](../../lib/features/retail/worker_terminal_screen.dart#L1513) | `_WorkerTerminalScreenState` |
| M129 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L2279](../../lib/features/retail/worker_terminal_screen.dart#L2279) | `_WorkerTerminalScreenState` |
| M130 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L2385](../../lib/features/retail/worker_terminal_screen.dart#L2385) | `_WorkerTerminalScreenState` |
| M131 | Dialog (`showDialog`) | [features/retail/worker_terminal_screen.dart:L2460](../../lib/features/retail/worker_terminal_screen.dart#L2460) | `_WorkerTerminalScreenState` |
| M132 | Bottom sheet (`showModalBottomSheet`) | [features/retail/worker_terminal_screen.dart:L2627](../../lib/features/retail/worker_terminal_screen.dart#L2627) | `_WorkerTerminalScreenState` |
| M133 | Dialog (`showDialog`) | [features/sacco/sacco_management_screen.dart:L399](../../lib/features/sacco/sacco_management_screen.dart#L399) | `_SaccoManagementScreenState` |
| M134 | Dialog (`showDialog`) | [features/sacco/sacco_management_screen.dart:L489](../../lib/features/sacco/sacco_management_screen.dart#L489) | `_SaccoManagementScreenState` |
| M135 | Dialog (`showDialog`) | [features/sacco/sacco_management_screen.dart:L566](../../lib/features/sacco/sacco_management_screen.dart#L566) | `_SaccoManagementScreenState` |
| M136 | Dialog (`showDialog`) | [features/sacco/sacco_management_screen.dart:L660](../../lib/features/sacco/sacco_management_screen.dart#L660) | `_SaccoManagementScreenState` |
| M137 | Dialog (`showDialog`) | [features/sectors/agriculture_workspace_screen.dart:L286](../../lib/features/sectors/agriculture_workspace_screen.dart#L286) | `_State` |
| M138 | Dialog (`showDialog`) | [features/sectors/agriculture_workspace_screen.dart:L333](../../lib/features/sectors/agriculture_workspace_screen.dart#L333) | `_State` |
| M139 | Dialog (`showDialog`) | [features/sectors/fuel_workspace_screen.dart:L297](../../lib/features/sectors/fuel_workspace_screen.dart#L297) | `_State` |
| M140 | Dialog (`showDialog`) | [features/sectors/fuel_workspace_screen.dart:L338](../../lib/features/sectors/fuel_workspace_screen.dart#L338) | `_State` |
| M141 | Dialog (`showDialog`) | [features/sectors/industry_modules_screen.dart:L82](../../lib/features/sectors/industry_modules_screen.dart#L82) | `_IndustryModulesScreenState` |
| M142 | Dialog (`showDialog`) | [features/sectors/industry_modules_screen.dart:L641](../../lib/features/sectors/industry_modules_screen.dart#L641) | `_IndustryModulesScreenState` |
| M143 | Dialog (`showDialog`) | [features/sectors/industry_modules_screen.dart:L750](../../lib/features/sectors/industry_modules_screen.dart#L750) | `_IndustryModulesScreenState` |
| M144 | Dialog (`showDialog`) | [features/sectors/industry_modules_screen.dart:L838](../../lib/features/sectors/industry_modules_screen.dart#L838) | `_IndustryModulesScreenState` |
| M145 | Dialog (`showDialog`) | [features/sectors/industry_modules_screen.dart:L887](../../lib/features/sectors/industry_modules_screen.dart#L887) | `_IndustryModulesScreenState` |
| M146 | Dialog (`showDialog`) | [features/sectors/logistics_workspace_screen.dart:L274](../../lib/features/sectors/logistics_workspace_screen.dart#L274) | `_State` |
| M147 | Dialog (`showDialog`) | [features/sectors/logistics_workspace_screen.dart:L335](../../lib/features/sectors/logistics_workspace_screen.dart#L335) | `_State` |
| M148 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/logistics_workspace_screen.dart:L420](../../lib/features/sectors/logistics_workspace_screen.dart#L420) | `_State` |
| M149 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/pharmacy_workspace_screen.dart:L371](../../lib/features/sectors/pharmacy_workspace_screen.dart#L371) | `_State` |
| M150 | Dialog (`showDialog`) | [features/sectors/pharmacy_workspace_screen.dart:L481](../../lib/features/sectors/pharmacy_workspace_screen.dart#L481) | `_State` |
| M151 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/pharmacy_workspace_screen.dart:L539](../../lib/features/sectors/pharmacy_workspace_screen.dart#L539) | `_State` |
| M152 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/restaurant_workspace_screen.dart:L348](../../lib/features/sectors/restaurant_workspace_screen.dart#L348) | `_State` |
| M153 | Dialog (`showDialog`) | [features/sectors/restaurant_workspace_screen.dart:L427](../../lib/features/sectors/restaurant_workspace_screen.dart#L427) | `_State` |
| M154 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/restaurant_workspace_screen.dart:L478](../../lib/features/sectors/restaurant_workspace_screen.dart#L478) | `_State` |
| M155 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/school_workspace_screen.dart:L326](../../lib/features/sectors/school_workspace_screen.dart#L326) | `_State` |
| M156 | Dialog (`showDialog`) | [features/sectors/school_workspace_screen.dart:L417](../../lib/features/sectors/school_workspace_screen.dart#L417) | `_State` |
| M157 | Dialog (`showDialog`) | [features/sectors/school_workspace_screen.dart:L482](../../lib/features/sectors/school_workspace_screen.dart#L482) | `_State` |
| M158 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/school_workspace_screen.dart:L530](../../lib/features/sectors/school_workspace_screen.dart#L530) | `_State` |
| M159 | Dialog (`showDialog`) | [features/sectors/service_workspace_screen.dart:L260](../../lib/features/sectors/service_workspace_screen.dart#L260) | `_State` |
| M160 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/service_workspace_screen.dart:L333](../../lib/features/sectors/service_workspace_screen.dart#L333) | `_State` |
| M161 | Dialog (`showDialog`) | [features/sectors/trade_workspace_screen.dart:L283](../../lib/features/sectors/trade_workspace_screen.dart#L283) | `_State` |
| M162 | Bottom sheet (`showModalBottomSheet`) | [features/sectors/trade_workspace_screen.dart:L342](../../lib/features/sectors/trade_workspace_screen.dart#L342) | `_State` |
| M163 | Dialog (`showDialog`) | [features/sectors/trade_workspace_screen.dart:L427](../../lib/features/sectors/trade_workspace_screen.dart#L427) | `_State` |
| M164 | Dialog (`showDialog`) | [features/settings/business_audit_history_screen.dart:L27](../../lib/features/settings/business_audit_history_screen.dart#L27) | `_BusinessAuditHistoryScreenState` |
| M165 | Dialog (`showDialog`) | [features/settings/data_management_screen.dart:L113](../../lib/features/settings/data_management_screen.dart#L113) | `_DataManagementScreenState` |
| M166 | Dialog (`showDialog`) | [features/settings/data_management_screen.dart:L182](../../lib/features/settings/data_management_screen.dart#L182) | `_DataManagementScreenState` |
| M167 | Dialog (`showDialog`) | [features/settings/data_management_screen.dart:L246](../../lib/features/settings/data_management_screen.dart#L246) | `_DataManagementScreenState` |
| M168 | Dialog (`showDialog`) | [features/settings/data_management_screen.dart:L334](../../lib/features/settings/data_management_screen.dart#L334) | `_DataManagementScreenState` |
| M169 | Dialog (`showDialog`) | [features/settings/data_management_screen.dart:L449](../../lib/features/settings/data_management_screen.dart#L449) | `_DataManagementScreenState` |
| M170 | Bottom sheet (`showModalBottomSheet`) | [features/supplier/supplier_home_screen.dart:L192](../../lib/features/supplier/supplier_home_screen.dart#L192) | `_SupplierHomeScreenState` |
| M171 | Bottom sheet (`showModalBottomSheet`) | [features/unified_agenda/presentation/unified_agenda_sheet.dart:L165](../../lib/features/unified_agenda/presentation/unified_agenda_sheet.dart#L165) | `_UnifiedAgendaSheetState` |
| M172 | Dialog (`showDialog`) | [features/vault/widgets/enterprise_document_detail_screen.dart:L253](../../lib/features/vault/widgets/enterprise_document_detail_screen.dart#L253) | `_EnterpriseDocumentDetailScreenState` |
| M173 | Dialog (`showDialog`) | [features/water/water_billing_screen.dart:L61](../../lib/features/water/water_billing_screen.dart#L61) | `_WaterBillingScreenState` |
| M174 | Dialog (`showDialog`) | [features/water/water_collector_sheet_screen.dart:L31](../../lib/features/water/water_collector_sheet_screen.dart#L31) | `_WaterCollectorSheetScreenState` |
| M175 | Dialog (`showDialog`) | [features/water/water_customer_list_screen.dart:L85](../../lib/features/water/water_customer_list_screen.dart#L85) | `_WaterCustomerListScreenState` |
| M176 | Dialog (`showDialog`) | [features/water/water_customer_registration_screen.dart:L112](../../lib/features/water/water_customer_registration_screen.dart#L112) | `_WaterCustomerRegistrationScreenState` |
| M177 | Dialog (`showDialog`) | [features/water/water_repair_tickets_screen.dart:L35](../../lib/features/water/water_repair_tickets_screen.dart#L35) | `_WaterRepairTicketsScreenState` |
| M178 | Dialog (`showDialog`) | [features/water/water_repair_tickets_screen.dart:L138](../../lib/features/water/water_repair_tickets_screen.dart#L138) | `_WaterRepairTicketsScreenState` |
| M179 | Bottom sheet (`showModalBottomSheet`) | [main.dart:L850](../../lib/main.dart#L850) | `_TmgEnterpriseAppState` |
| M180 | Bottom sheet (`showModalBottomSheet`) | [main.dart:L856](../../lib/main.dart#L856) | `_TmgEnterpriseAppState` |
| M181 | Bottom sheet (`showModalBottomSheet`) | [services/exports/voucher_print_service.dart:L231](../../lib/services/exports/voucher_print_service.dart#L231) | `VoucherPrintService` |
| M182 | Dialog (`showDialog`) | [widgets/boss_enterprise_bi_and_docs_card.dart:L45](../../lib/widgets/boss_enterprise_bi_and_docs_card.dart#L45) | `_BossEnterpriseBiAndDocsCardState` |
| M183 | Dialog (`showDialog`) | [widgets/boss_enterprise_bi_and_docs_card.dart:L202](../../lib/widgets/boss_enterprise_bi_and_docs_card.dart#L202) | `_BossEnterpriseBiAndDocsCardState` |
| M184 | Bottom sheet (`showModalBottomSheet`) | [widgets/boss_enterprise_bi_and_docs_card.dart:L588](../../lib/widgets/boss_enterprise_bi_and_docs_card.dart#L588) | `_BossEnterpriseBiAndDocsCardState` |
| M185 | Bottom sheet (`showModalBottomSheet`) | [widgets/boss_enterprise_bi_and_docs_card.dart:L611](../../lib/widgets/boss_enterprise_bi_and_docs_card.dart#L611) | `_BossEnterpriseBiAndDocsCardState` |
| M186 | Bottom sheet (`showModalBottomSheet`) | [widgets/boss_enterprise_bi_and_docs_card.dart:L635](../../lib/widgets/boss_enterprise_bi_and_docs_card.dart#L635) | `_BossEnterpriseBiAndDocsCardState` |
| M187 | Dialog (`showDialog`) | [widgets/country_phone_field.dart:L16](../../lib/widgets/country_phone_field.dart#L16) | `—` |
| M188 | Dialog (`showDialog`) | [widgets/external_stakeholder_portal_sheet.dart:L157](../../lib/widgets/external_stakeholder_portal_sheet.dart#L157) | `_ExternalStakeholderPortalSheetState` |
| M189 | Bottom sheet (`showModalBottomSheet`) | [widgets/outcome_marketplace_widgets.dart:L103](../../lib/widgets/outcome_marketplace_widgets.dart#L103) | `OutcomeCardSpec` |
| M190 | Dialog (`showDialog`) | [widgets/outcome_marketplace_widgets.dart:L235](../../lib/widgets/outcome_marketplace_widgets.dart#L235) | `OutcomeCardSpec` |
| M191 | Dialog (`showDialog`) | [widgets/outcome_marketplace_widgets.dart:L431](../../lib/widgets/outcome_marketplace_widgets.dart#L431) | `OutcomeCardSpec` |
| M192 | Bottom sheet (`showModalBottomSheet`) | [widgets/power_bi_chart.dart:L229](../../lib/widgets/power_bi_chart.dart#L229) | `_PowerBiSuiteState` |
| M193 | Bottom sheet (`showModalBottomSheet`) | [widgets/proactive_daily_briefing_banner.dart:L176](../../lib/widgets/proactive_daily_briefing_banner.dart#L176) | `_ProactiveDailyBriefingBannerState` |
| M194 | Bottom sheet (`showModalBottomSheet`) | [widgets/receipt_preview_sheet.dart:L115](../../lib/widgets/receipt_preview_sheet.dart#L115) | `—` |
| M195 | Bottom sheet (`showModalBottomSheet`) | [widgets/tmg_ai_copilot_sheet.dart:L525](../../lib/widgets/tmg_ai_copilot_sheet.dart#L525) | `_TmgAiCopilotSheetState` |
| M196 | Bottom sheet (`showModalBottomSheet`) | [widgets/tmg_chat_box.dart:L400](../../lib/widgets/tmg_chat_box.dart#L400) | `_TmgChatBoxState` |
| M197 | Dialog (`showDialog`) | [widgets/tmg_chat_box.dart:L476](../../lib/widgets/tmg_chat_box.dart#L476) | `_TmgChatBoxState` |
| M198 | Dialog (`showDialog`) | [widgets/tmg_chat_box.dart:L691](../../lib/widgets/tmg_chat_box.dart#L691) | `_TmgChatBoxState` |
| M199 | Dialog (`showDialog`) | [widgets/tmg_confirm.dart:L11](../../lib/widgets/tmg_confirm.dart#L11) | `—` |
| M200 | Dialog (`showDialog`) | [widgets/tmg_legal_sheet.dart:L36](../../lib/widgets/tmg_legal_sheet.dart#L36) | `TmgLegal` |
| M201 | Dialog (`showDialog`) | [widgets/tmg_marketplace_sheet.dart:L29](../../lib/widgets/tmg_marketplace_sheet.dart#L29) | `_TmgMarketplaceSheetState` |
| M202 | Dialog (`showDialog`) | [widgets/tmg_marketplace_sheet.dart:L108](../../lib/widgets/tmg_marketplace_sheet.dart#L108) | `_TmgMarketplaceSheetState` |
| M203 | Dialog (`showDialog`) | [widgets/tmg_messenger.dart:L78](../../lib/widgets/tmg_messenger.dart#L78) | `TmgMessenger` |
| M204 | Bottom sheet (`showModalBottomSheet`) | [widgets/tmg_notification_center.dart:L19](../../lib/widgets/tmg_notification_center.dart#L19) | `TmgNotificationCenter` |
| M205 | Dialog (`showDialog`) | [widgets/tmg_role_settings_sheet.dart:L229](../../lib/widgets/tmg_role_settings_sheet.dart#L229) | `_TmgRoleSettingsSheetState` |
| M206 | Dialog (`showDialog`) | [widgets/tmg_role_settings_sheet.dart:L335](../../lib/widgets/tmg_role_settings_sheet.dart#L335) | `_TmgRoleSettingsSheetState` |
| M207 | Bottom sheet (`showModalBottomSheet`) | [widgets/tmg_role_settings_sheet.dart:L1235](../../lib/widgets/tmg_role_settings_sheet.dart#L1235) | `_TmgRoleSettingsSheetState` |
| M208 | Dialog (`showDialog`) | [widgets/tmg_universal_document_editor.dart:L111](../../lib/widgets/tmg_universal_document_editor.dart#L111) | `_TmgUniversalDocumentEditorState` |
