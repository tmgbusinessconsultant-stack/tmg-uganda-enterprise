# 01. TMG Enterprise & TMG Device Studio — Master System Architecture & Worktree Map

## 1. How the Two Applications Connect
1. **TMG Enterprise (`lib/` — Web, Android, iOS, Windows, macOS):**
   - **Live URLs:** `https://tmgbusinessconsulting.com` & `https://web.app`
   - **Role:** Central Cloud Business OS (POS, Inventory, Accounting, Payroll, Water Utility, SACCO, Rentals, Marketplace, AI Executive Copilot, and Station Provisioning).
2. **TMG Device Studio (`apps/tmg_device_studio/` — Windows/macOS/Linux Desktop Agent):**
   - **Role:** Technician & Front-Desk Workstation App (USB PnP Diagnostics, 10 OEM Checklists, Owner Consent OTP, QR Compliance PDFs, 7-Module Live Intelligence Console, AI Repair Copilot, Call Center, and Cyber-Cafe Meter).
3. **Cloud Backends:**
   - **Firebase (`functions/index.js` + `firestore.rules`):** Multi-tenant database, authentication, role-based permissions, and billing enforcement.
   - **Render Cloud API (`render-backend/server.js` — `https://onrender.com`):** AI Proxy (`/api/ai-proxy`), Device Station Heartbeats (`/api/device-intel/*`), Public QR Certificate Verification (`/verify/:certificateId`), and Digital Receipt Passports (`/receipt/:receiptNumber`).

---

## 2. Complete Worktree Directory Map (`C:\Projects\tmg_app\`)

| Folder / File | Purpose (WHY It Exists) | Key Files Inside |
| :--- | :--- | :--- |
| `lib\features\authentication\` | Landing page, Login, Sign-up, App Lock & Market Gate | `auth_gate_screen.dart`, `app_lock_entry_screen.dart` |
| `lib\features\dashboard\` | Boss Executive Dashboard, KPI Cards & BI Copilots | `boss_dashboard_screen.dart`, `ask_business_copilot_card.dart` |
| `lib\features\retail\` | POS Checkout Terminal, Receipts & Customer Sheets | `worker_terminal_screen.dart`, `pos_receipts_customers_sheet.dart` |
| `lib\features\inventory\` | Product Catalog, Stock Levels & Supplier Procurement | `catalog_inventory_screen.dart` |
| `lib\features\operations\` | Daily Business Operations, Supplier Orders & Exports | `business_operations_screen.dart` |
| `lib\features\enterprise\` | Enterprise Workspace, Audit Compliance & AI Copilot | `bos_enterprise_workspace_screen.dart`, `audit_compliance_dashboard_screen.dart` |
| `lib\features\ai_center\` | AI Document Intelligence & Permission Governance | `tmg_ai_center_screen.dart`, `document_permissions.dart` |
| `lib\features\device_intelligence\` | Admin Portal to provision `station.json` & view fleet | `device_hardware_probe_hub.dart`, `android_connector_service.dart` |
| `lib\features\water\` | Water Utility Billing, Meter Reading & Collectors | `water_billing_screen.dart`, `water_collector_sheet_screen.dart` |
| `lib\features\sacco\` | SACCO Microfinance Loans, Savings & Member Ledgers | `sacco_management_screen.dart` |
| `lib\features\rentals\` | Property & Asset Rental Contracts & Invoicing | `rental_management_screen.dart` |
| `lib\features\telecom_counter\` | Airtime, Mobile Money & Telecom Counter Operations | `telecom_counter_screen.dart` |
| `lib\features\partners\` | B2B Partner Network, Jobs, Wallets & Disputes | `partner_hub_screen.dart` |
| `lib\features\vault\` | Tamper-Evident Document Vault & Review Governance | `tmg_document_vault_screen.dart` |
| `lib\features\settings\` | Boss Profile, Audit History & Data Backup/Restore | `boss_profile_editor_screen.dart`, `data_management_screen.dart` |
| `lib\core\` | Currencies, Tax Rules, Theme, RBAC & Ontology Models | `currency_service.dart`, `market_config.dart`, `tenant_data_context.dart` |
| `lib\services\` | Math Engines, Knowledge Graph, Sync & Security | `enterprise_p2_engine.dart`, `forecast_engine.dart`, `business_graph_engine.dart` |
| `apps\tmg_device_studio\lib\` | Standalone Workstation Diagnostic & Service Desk | `main.dart`, `device_studio_agent_service.dart`, `intelligence_command_center.dart`, `ai_omnichannel_desk.dart` |
| `web\` & `version.json` | Web SEO, Custom Domain (`CNAME`), Auto-Cache Refresh | `web\index.html`, `web\CNAME`, `version.json` |
| `.github\workflows\` | Automated CI Testing & Multi-Platform Installer Builder | `ci_release.yml` |
