# TMG Navigation Architecture

## Current-state audit

| Concern | Current behavior | Evidence / risk |
|---|---|---|
| Root entry | `MaterialApp.home` chooses personal, supplier, role workspace, ecosystem, app-lock or auth gate. | [main.dart](../../lib/main.dart#L443). One root conditional owns many unrelated entry states. |
| Route model | No central typed route table is wired. `onGenerateRoute` special-cases `/developers` and `/developer-portal`; screens mostly use imperative `Navigator.push` and role-tab indexes. | [main.dart](../../lib/main.dart#L386), [main.dart](../../lib/main.dart#L673). Browser URL, restore, nested navigation and deep links are not a consistent contract. |
| Role tabs | BOSS default has Home, Stock, AI Center, Market, POS; ADMIN, SUPERVISOR, ACCOUNTANT and WORKER get different arrays/pages. | [main.dart](../../lib/main.dart#L673), [main.dart](../../lib/main.dart#L721). Labels are hardcoded and functionality depends on index alignment. |
| Desktop navigation | At width >=600 the app renders a 224 px left ListView sidebar. The declared Material `NavigationRailTheme` is not used as a `NavigationRail`. | [main.dart](../../lib/main.dart#L821), [main.dart](../../lib/main.dart#L1146), [main.dart](../../lib/main.dart#L1198). At 768 px this leaves only 544 px for content before dividers, not the 80 px rail documented in the existing design standard. |
| Mobile navigation | Below 600 px it uses a Material `NavigationBar`; the default workspace exposes up to five destinations. | [main.dart](../../lib/main.dart#L1321), [main.dart](../../lib/main.dart#L721). Personal and partner/supplier areas have separate shells. |
| Top bar | Country/role title, AI, manual sync state, payment-status chip, settings and logout. No global search, business/branch context control, notification center entry or breadcrumb. | [main.dart](../../lib/main.dart#L873), [main.dart](../../lib/main.dart#L910). Large action set is compressed into overflow on compact widths. |
| Guard behavior | Named route requests may be redirected to PartnerHub or SupplierHome if `canAccessRoute` rejects a route. UI destinations themselves are not derived from one capability registry. | [main.dart](../../lib/main.dart#L386), [tmg_store.dart](../../lib/services/offline/tmg_store.dart#L3767). |
| Context switching | Active business/branch/currency are displayed in parts of the shell; explicit, globally consistent business and branch switchers are not present in the top bar. | [main.dart](../../lib/main.dart#L1210). |
| Back/restore | Native `Navigator` stack is used by in-screen pushes; shell tabs use `IndexedStack`. A canonical selected destination restoration or browser-history policy was not found. | [main.dart](../../lib/main.dart#L1146). |
| Deep links | No route manifest/route parser is wired in root `MaterialApp`; typed URL/deep-link mapping needs a design and tests. | [main.dart](../../lib/main.dart#L170), [main.dart](../../lib/main.dart#L386). |

### Phase 0 implementation status — 2027-01-01

The table above is the original audit snapshot. Current implementation and remaining work are:

| Navigation section | Status | Current implementation / remaining work |
|---|---|---|
| Desktop sidebar | IMPLEMENTED | [tmg_app_shell.dart](../../lib/core/navigation/tmg_app_shell.dart) has an expanded/collapsed sidebar with tooltips, a visible scrollbar, and lazy rows for the full filtered destination list. Collapse state is local and is not persisted per user/device. `desktop sidebar scrolls all destinations beyond the first five` in [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart) scrolls through 20 test destinations at 1440×900. |
| Tablet rail | IMPLEMENTED | Icon rail is used at 768px; labels remain accessible and appear as tooltips. Verified at Arabic RTL and 200% text scale by `shell responds at tablet size with Arabic and 200% text` in [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart). |
| Mobile bottom navigation | IMPLEMENTED | Bar is capped at five destinations; verified at 375×812 and 200% text scale. A separate More destination/drawer for future destination sets over five has not been implemented. |
| Top bar and destination search | PARTIAL | Breadcrumb/title, business context, notification center, AI entry, language, theme and profile/sync actions are wired. The desktop search entry now visibly shows icon, localized label and `Ctrl+K` hint with `ColorScheme` surface/foreground roles; light/dark and English/Arabic rendering and button-to-palette behavior are covered by [tmg_app_shell_test.dart](../../test/tmg_app_shell_test.dart). Ctrl/Cmd+K opens a role-filtered **destination-only** palette. It is not global search across orders, customers, inventory or documents; no unread notification count or indexed entity search is claimed. |
| Business and branch context | PARTIAL | Business switching uses existing `ConversationAuthorizationService` and `TmgStore.switchActiveBusiness`. Branch identity is shown from store state but is read-only; there is no safe branch-switch API in the store. |
| Role/capability navigation | PARTIAL | The shell calls `TmgStore.canShowRouteInNavigation` to apply the existing worker/supplier restrictions without writing audit events just for rendering. Legacy role-string destination arrays remain in `main.dart`; this is neither a complete capability matrix nor server-side authorization. |
| Route, back and deep-link lifecycle | NOT IMPLEMENTED IN PHASE 0 | Existing root route handlers and home behavior were kept. Shell selection is local widget state; typed routes, deep-link/refresh, browser history, native-back and per-actor direct-access tests remain open. |
| Localization and responsive/RTL | PARTIAL | Arabic directionality and 200% text scaling are tested at 375×812, 768×1024 and 1440×900. Shell keys are translated in English and Arabic; Luganda/Swahili generated shell strings remain English fallbacks. This does not certify every route or screen at these sizes. |

### Navigation rules to preserve while migrating

1. A route is never an authorization boundary. Hide destinations for discoverability, then enforce permission and tenant/branch scope in domain/service and Firebase rules.
2. The selected tenant, branch and role are explicit route context; switching one resets incompatible filters and invalidates queries.
3. Keep the existing direct tasks fast: cashier -> POS; supervisor -> operations queue; accountant -> ledger/reporting; owner -> dashboard and operations; platform admin -> platform control plane.
4. Preserve route intent on login/verification redirect, but re-evaluate permission after session hydration. Do not silently route denied financial operations to another page.
5. Browser back restores the previous route/filter state; mobile back dismisses modal/sheet first, then pops page, then returns to role home.
6. Every deep link carries only an opaque resource ID; server authorization resolves the actual data. Never place secrets, PINs or sensitive tenant data in the URL.

## Target navigation

Use a typed route tree (e.g. `go_router` or a small equivalent chosen after dependency review) with path + typed `extra` only for transient UI data. Preserve stable, shareable URLs for list/object/report pages; route guards depend on hydrated session + authoritative capability resolver. Avoid adding routing until route names, URLs and test migration are agreed.

### Desktop sidebar (1440 px)

Use a persistent 248 px expanded sidebar; collapsed width 72 px, with visible tooltips and accessible labels. Sidebar content is scrollable independently of page content. Persist collapsed state per user/device. Section labels are not interactive; only entitlements/capabilities show destinations. Current selection uses icon, label and shape/contrast—not color alone. Group order:

| Order | Section | Destinations (icon family) | Default eligible roles |
|---:|---|---|---|
| 1 | **Workspace** | Overview (dashboard), My work (checklist), Approvals (task_alt; count badge) | Every role, permission-filtered |
| 2 | **Sales** | Point of sale (point_of_sale), Orders & receipts (receipt_long), Customers (people), Returns (assignment_return) | Owner, manager, cashier; customer access is limited |
| 3 | **Inventory & buying** | Catalog (inventory_2), Stock counts (fact_check), Transfers (swap_horiz), Suppliers (local_shipping), Purchase orders (shopping_cart) | Owner, manager, storekeeper |
| 4 | **Operations** | Industry workspace (business), Water / pharmacy / school / fuel / other enabled sector (sector icon), Team & shifts (groups) | Sector-enabled roles |
| 5 | **Finance** | Ledger (account_balance), Payments & payouts (payments), Reconciliation (compare_arrows), Reports & tax (query_stats) | Owner, accountant, delegated approver |
| 6 | **Commerce** | Marketplace (storefront), Partner network (hub), Customer channels (shopping_bag) | Owner, marketplace partner |
| 7 | **Insights** | Reports (bar_chart), Forecasts (trending_up), Executive cockpit (monitoring) | Owner, analyst, delegated managers |
| 8 | **Governance** | Audit history (history), Roles & access (admin_panel_settings), Devices & security (security), Policies / approvals (policy) | Owner, platform admin only for platform scope |
| 9 | **AI & tools** | AI center (auto_awesome), Documents & vault (folder_open), Automations (account_tree), Integrations (extension) | Capability/plan-gated |
| 10 | **Settings** | Business, Branches, Staff, Billing, Language & appearance, Data & backup, Help | Owner/admin; staff sees own profile and support |

`Approvals` badge is count of actionable, permission-filtered work—not all notifications. Avoid showing plan upsell as a core navigation destination for staff. Sector nav is generated from tenant configuration, not all available industries.

### Proposed grouped sidebar for product-owner approval — draft only

This eight-group proposal responds to the owner-reviewed Zoho Books benchmark. It is not implemented and is not an approved information architecture. Destination membership and visibility must come from the authoritative capability registry; do not infer access from role-name strings. Hide groups that have no destinations for the current actor/workspace.

| Order | Proposed group | Candidate destinations (capability-filtered) |
|---:|---|---|
| 1 | Workspace | Overview, My work, Approvals |
| 2 | Sales | Point of sale, Orders & receipts, Customers, Returns |
| 3 | Inventory & procurement | Catalog, Stock counts, Transfers, Suppliers, Purchase orders |
| 4 | Operations | Enabled sector workspaces, Team & shifts, branch operations |
| 5 | Finance | Ledger, Payments & payouts, Reconciliation, Reports & tax |
| 6 | Commerce & partners | Marketplace, Customer channels, Partner network, Delivery |
| 7 | Insights & AI | Reports/forecasts, Executive cockpit, AI center, Documents, Automations |
| 8 | Governance & settings | Audit history, Roles & access, Devices & security, Business/branches/staff, Billing, Integrations, Help |

**Decision required:** approve, rename, combine, or split these groups during the capability-registry design. Until then, retain the current role destination arrays and the existing Phase 0 shell behavior.

### Top bar

**Left:** menu/collapse control; page title plus breadcrumbs. **Context controls:** business switcher (only if multiple memberships) and branch selector (All/authorized branches; always visible in data-sensitive screens). **Center:** global search field; Ctrl/Cmd+K command palette. **Right:** sync health with queued count and last-success time; notification center with unread count; help; locale; theme; profile menu. Avoid duplicating account actions in two top-level locations.

Search result groups: screens/actions, customers, orders/receipts, catalog/SKUs, documents, reports. The server/search index must apply the same authorization and tenant scope as the target page. Recent items are user- and tenant-scoped; command palette supports keyboard, arrow navigation, Escape and screen-reader labels.

### Responsive shells

| Viewport/content width | Shell |
|---|---|
| Mobile 375 px (compact `<600`) | One-pane route, 56 px app bar, bottom navigation with up to 5 high-frequency destinations; `More` drawer for rest. Context switcher in app-bar menu; page-level filters in a sheet. POS remains a dedicated full-screen task flow with pinned cart summary. |
| Tablet 768 px (medium `600–839`) | 72–80 px icon rail, no 224 px full sidebar; labels on selection/tooltip, optional secondary list pane only when space allows. One content pane at 768 for dense work forms. |
| Desktop 1440 px (large `>=1200`) | 248 px collapsible sidebar + page region; list-detail panes allowed for lists; max content width 1440 px; a third inspector pane only on very wide monitor and only for an active workflow. |
| Large/ultrawide >=1600 | Keep content max width and use spare width for inspector/preview, not longer text lines or more dashboard cards. |

**Phase 0 breakpoint status:** [core/theme/tmg_breakpoints.dart](../../lib/core/theme/tmg_breakpoints.dart) is now the sole source; the duplicate `core/tmg_breakpoints.dart` was removed. The shell uses the rail from 600px to 1199px and the desktop sidebar from 1200px, so widths 840–1199 currently remain rail layouts rather than adopting the target desktop shell.

### Role-to-home and permitted navigation

| Actor | Home | Primary nav (5 max on phone) | Guard contract |
|---|---|---|---|
| Platform ADMIN | Platform overview | Clients, Operations, Security, Release/Integrations | Platform claims + platform-admin record; no tenant access unless separately granted. |
| BOSS / OWNER | Business overview | Home, POS, Inventory, Customers, More | Tenant owner membership; finance, team, governance and branch scope remain explicit. |
| MANAGER / SUPERVISOR | My work / operations | Work, POS (if granted), Stock, Approvals, More | Permission + branch scope, approval delegation recorded. |
| ACCOUNTANT / FINANCE | Finance overview | Ledger, Reconciliation, Reports, Documents, More | Read/write permissions split; never infer authority from a finance label. |
| WORKER / CASHIER | POS terminal | POS, Receipts, Shift, Help, More (only if granted) | Restricted to current branch, assigned shift and allowed actions; refund/discount threshold escalation. |
| SUPPLIER | Supplier work queue | Orders, Deliveries, Statements, Profile, Help | Supplier identity and linked tenant order scope; no tenant-wide browse. |
| Partner / rider / delivery company | Partner hub | Jobs, Route, Earnings, Messages, Profile | Verified partner identity, only assigned jobs and own wallet. |
| Personal user | Personal home | Home, Money, Tasks, Documents, More | Personal data partition independent of business workspace. |
| Customer | Customer order/account route | Orders, Support, Profile (small customer shell) | Own account/order only; not a business-workspace role. |

The current platform has no distinct customer screen class in the named scan; customer-facing order/account portal is therefore a **gap**, not an assumed existing destination.

## Product references

- M3 navigation rail guidelines describe rails as mid-size navigation with 3–7 destinations [S1](./06_SOURCES.md#s1-material-3-navigation-rail).
- Flutter says responsive layout fits available space while adaptive design changes how controls remain usable [S2](./06_SOURCES.md#s2-flutter-adaptive-responsive).
- Stripe documents sidebar primary navigation, cross-resource search, home overview and shortcuts [S10](./06_SOURCES.md#s10-stripe-dashboard).
- NN/g recommends visibility of status, consistency, user control and recognition rather than recall [S7](./06_SOURCES.md#s7-nng-heuristics), [S8](./06_SOURCES.md#s8-nng-recognition-recall).

## Acceptance tests for the shell

- Route every destination directly from cold start and through browser refresh; verify selected nav and breadcrumbs.
- Change role, tenant and branch while a list/object page is open; assert no stale cross-context data remains.
- Attempt direct URL access for an unauthorized route and object ID; expect explicit denied state, no data leakage, and an audit event for sensitive denied actions where policy requires.
- Verify system back / browser back / Escape order with route, dialog, bottom sheet and unsaved form.
- Screen sizes: 375×812, 768×1024, 1440×900, plus 320 px minimum and 200% text scale. At 768 px ensure rail not expanded sidebar.
- Keyboard-only and screen-reader test the palette, global search, context switchers, badges and collapsed sidebar.
- Arabic: side navigation and breadcrumbs mirror with correct directional punctuation; numbers, amounts and IDs use locale-aware formatting.
