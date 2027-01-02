# TMG Design System Specification

## Basis and evidence

The original audit found executive colors, type and spacing in [app_theme.dart](../../lib/core/theme/app_theme.dart), an independent root `ThemeData` in `main.dart`, and two competing breakpoint classes. Phase 0 has since wired the root to the shared light/dark theme and retained one canonical breakpoint source. The status below distinguishes implemented foundation work from the broader design-system certification still required.

Recommendations are grounded in current Material 3, Flutter adaptive/accessibility/performance/internationalization guidance and WCAG 2.2 [S1–S6](./06_SOURCES.md). Exact values below are proposed TMG product tokens, not claims that the sources prescribe those exact values.

## Phase 0 implementation status — 2027-01-01

| Design-system section | Status | Implemented | Remaining |
|---|---|---|---|
| Color, typography, spacing, radius and elevation tokens | IMPLEMENTED AS A SINGLE SOURCE | [app_theme.dart](../../lib/core/theme/app_theme.dart) owns the shared token vocabulary and light/dark `ThemeData`; `main.dart` now supplies `TmgTheme.light()` and `TmgTheme.dark()` to `MaterialApp`. The app shell overrides the generic brand-colored `AppBarTheme` locally with `ColorScheme.surface` / `onSurface`, so legacy non-shell pages are not restyled in Phase 0. | Contrast pairs, locale-specific fallback and all existing ad-hoc component values have not been comprehensively audited or migrated. |
| Control size and text scaling | PARTIAL | Medium control height/minimum button height is 48dp; caption/KPI labels were raised to 12sp. `test/tmg_app_shell_test.dart` verifies shell layout at 200% text scale. | No automated assertion covers every rendered target or every screen at 200%; full-page truncation/overflow audit remains. |
| Shared states and navigation components | PARTIAL | Semantic loading, empty, retryable error, offline and permission-denied widgets are available in [tmg_state_views.dart](../../lib/core/widgets/tmg_state_views.dart); shell-level cases are tested. | Existing module screens have not all adopted these components or passed state/accessibility certification. |
| Responsive shell | PARTIAL | Desktop collapsible sidebar with visible scrollbar, tablet rail and mobile navigation capped at five destinations are implemented. Shell tests cover 375×812, 768×1024 and 1440×900; a long desktop list scrolls through 20 destinations. | Tablet rail currently remains through 1199px; widths 840–1199, ultrawide behavior and per-screen layouts are not fully certified against the specification. A `More` affordance for future mobile lists longer than five remains unimplemented. |
| RTL / localization | PARTIAL | Arabic shell layout is tested at all three checkpoints and 200% text scale. | Luganda/Swahili shell entries remain English fallback; module-specific RTL and long-translation behavior are not verified. |
| Accessibility release checklist | PARTIAL | Shell/state semantics and a keyboard shortcut are tested. | Manual TalkBack/VoiceOver/web screen-reader review, focus-order review, contrast measurements, full hit-target audit and all-menu keyboard tests remain open. |

## Reference principles

**Reference:** the owner-reviewed Zoho Books demo supplied on 2027-01-01. This is a product-owner visual benchmark, not a request to reproduce Zoho's brand or screen layout literally; no public demo URL was supplied.

| Principle | TMG application | Phase / status |
|---|---|---|
| Group navigation into at most about eight top-level groups, with expandable/flyout sub-destinations. | Treat the eight-group proposal in [02_NAVIGATION_ARCHITECTURE.md](./02_NAVIGATION_ARCHITECTURE.md) as a discussion draft. Resolve destination membership through the capability registry and obtain product-owner approval before implementation. | Phase 0 capability-registry starting point; **PROPOSED, NOT APPROVED OR IMPLEMENTED**. |
| Each dashboard card answers one operator question with a title, one primary number, one visual, and a period/filter; use generous whitespace and do not duplicate shell controls inside the page. | Apply to the owner dashboard; remove/reconcile in-page duplicate controls only after the shell/global-search contract is accepted. | Phase 2; **NOT IMPLEMENTED**. |
| Use one primary action color; reserve semantic colors for success, danger, and warning. Charts use consistent series colors with a legend and values. | Apply when redesigning dashboard cards/charts; audit existing hardcoded colors rather than copying the reference palette. | Phase 2; **NOT IMPLEMENTED**. |
| Use tabular numbers, right-align numeric list values, format currency consistently, and make values drill down to supporting detail. | Apply to owner dashboard KPIs, tables, and reports with currency- and locale-aware formatting. | Phase 2; **NOT IMPLEMENTED**. |

## Phase 0 visual QA findings and Phase 2 debt — 2027-01-01

The app shell was rendered in widget goldens at 375×812, 768×1024 and 1440×900, in light/dark and English/Arabic. Baseline and after captures are under [screenshots/phase0](./screenshots/phase0/). The search control is now visible in both themes and both locales; its foreground colors are asserted against `ColorScheme.onSurface` and `onSurfaceVariant`, with the primary label checked for at least 4.5:1 contrast. The shell top bar and sidebar use theme surface roles. The generic `appBarTheme` in [app_theme.dart](../../lib/core/theme/app_theme.dart) intentionally remains primary/on-primary for legacy module routes; only the common shell is changed.

The dashboard still has known dark-mode color debt, deliberately deferred to Phase 2:

- [`ExecutiveQuickHubCard._QuickTile`](../../lib/features/platform_v2/presentation/executive_quick_hub_card.dart#L392) uses `TmgColors.onBrand` (white) as the tile fill (`:411`), while its title at `:431` inherits the dark theme's light foreground. In the after desktop-dark capture this title is nearly invisible on the white tile.
- [`BossDashboardScreen`](../../lib/features/dashboard/boss_dashboard_screen.dart#L1334) hardcodes `TmgColors.deepNavy` on “BUSINESS PERFORMANCE & ANALYTICS”; that is difficult to read on the dark dashboard canvas.
- [`BossDashboardScreen`](../../lib/features/dashboard/boss_dashboard_screen.dart#L144) has a hardcoded white header and fixed light colors. Its top row also includes business/currency context, page entity search (`:313`), AI Layout & Effectiveness (`:365`), and notification actions (`:422`). [`ExecutiveQuickHubCard`](../../lib/features/platform_v2/presentation/executive_quick_hub_card.dart#L282) has its own branch and currency controls when shown.
- [`boss_dashboard_sections.dart`](../../lib/features/dashboard/boss_dashboard_sections.dart#L485) implements the page-level business-record search; `:634` opens a local notification outbox. These actions overlap visually with shell controls but do not have identical scope: shell search is destination navigation, shell notifications use `TmgNotificationCenter`, and shell AI opens the copilot. Reconcile or remove page controls only when Phase 2 defines the canonical behavior; do not remove them in Phase 0.
- The reported yellow-on-card text issue was not reproduced in this BOSS golden set. The currently visible gold announcement title in [boss_dashboard_screen.dart](../../lib/features/dashboard/boss_dashboard_screen.dart#L587) sits on a navy card and appears readable; verify the owner's exact card in Phase 2 rather than claiming it fixed.

These are observations from opened test captures, not a manual Chrome/device inspection. The web-server page remained at an app-lock entry and live shell control interaction is still unverified.

## Foundation tokens

### Color

Treat colors as semantic roles. Use `ColorScheme` roles and contrast-tested light/dark pairs rather than raw component-specific hex values.

| Role | Light proposal | Dark proposal | Use |
|---|---|---|---|
| Brand primary | `#0F2942` (retain current navy) | `#9CC7F4` | Main CTA, active navigation, focus-compatible non-text accents. |
| On primary | `#FFFFFF` | `#10243A` | Text/icon on primary. |
| Accent | Current gold `#D97706` only for limited accent; prefer darker `#8A4B00` for small text | `#F4B400` with dark foreground | Never use low-contrast yellow for text/badge meaning. |
| Canvas | `#F6F8FB` | `#09131F` | Page background. |
| Surface | `#FFFFFF` | `#0F2137` | Cards, fields, menus, sheets. |
| Elevated surface | `#FFFFFF` + border (no shadow by default) | `#162D4A` | Dialogs, popovers. |
| Text primary | `#17212B` | `#F8FAFC` | Body/headings. |
| Text secondary | `#4B5563` | `#CBD5E1` | Supporting text; still meet text contrast. |
| Border / control | `#64748B` | `#64748B` | Input boundaries, focus-independent state. |
| Success | `#146C43` | `#68D391` | Pair with icon and text. |
| Warning | `#7A4A00` | `#F6C453` | Pair with icon and text. |
| Error | `#B42318` | `#FF8A80` | Pair with icon and text. |
| Info | `#175CD3` | `#84CAFF` | Pair with icon and text. |

**Contrast gates:** WCAG 2.2 AA: normal text ≥4.5:1; large text ≥3:1; essential UI boundaries/graphics ≥3:1 against adjacent colors. Use a contrast checker in token tests. Do not use status color as the only signal. Disabled contrast exceptions do not excuse ambiguous inactive controls. Flutter recommends 48×48 logical-pixel tap targets; meet this for touch and keyboard focus as well. See [S3](./06_SOURCES.md#s3-flutter-accessibility), [S5](./06_SOURCES.md#s5-wcag-22).

### Typography

Use Noto Sans as bundled default; Noto Sans Arabic for Arabic script, with native fallback for Luganda/Swahili and digits. Test font fallback and line heights on actual devices. Replace fixed typography where it blocks OS text scaling; no max-line truncation for critical financial, legal or validation text.

| Style | Size / weight / line height | Use |
|---|---|---|
| Display | 32 / 700 / 1.15 | One page-level KPI or marketing headline only. |
| Headline | 24 / 700 / 1.2 | Page title or dialog title. |
| Title L | 20 / 700 / 1.25 | Main card/section heading. |
| Title | 16 / 600 / 1.35 | Table/row/card title. |
| Body L | 16 / 400 / 1.5 | Forms, long descriptions and touch-device body. |
| Body | 14 / 400 / 1.45 | Dense admin content. |
| Label | 12 / 600 / 1.4 | Labels, table metadata; keep contrast AA. |
| Caption | 12 / 500 / 1.35 | Secondary only; avoid 11 px except nonessential dense metadata. |
| Numeric / money | 14–24 / 600–700, tabular figures | Align decimal/grouping columns; respect currency scale and direction. |

Allow OS text scaling through at least 200% without clipped controls or horizontal page overflow. At 320–375 px, adapt to vertical stacking rather than reducing font size.

### Spacing, radius, elevation, motion

- **Spacing:** 4 px base; tokens 4, 8, 12, 16, 24, 32, 40, 48. Page padding 16 compact, 24 medium/desktop. Card gap 16, dense table row 48 minimum.
- **Radius:** 8 controls, 12 cards, 16 dialogs/sheets, 24 hero surfaces, pill only for status/compact badges. Keep radius from token set.
- **Elevation:** border first, shadows only to express overlay/raised plane. Avoid full-screen shadows, excessive blur and ornamental gradients.
- **Motion:** 100–150 ms micro-feedback; 180–240 ms modal/page transition; 250–300 ms charts only when motion is enabled. Respect reduced-motion preference; never animate value changes in a way that impairs reading.
- **Icons:** Material Symbols/Icons, one consistent optical size (20–24), label every icon-only action, no emoji or color-only status encoding. Mirror directional icons in RTL; do not mirror logos, currency marks, media controls or physical-device affordances.

## Components and behaviors

| Component | TMG contract |
|---|---|
| Buttons | One primary action per page/flow; secondary outlined/text, destructive red and confirmed. 48 px height, minimum 48×48 hit area, visible focus, loading state locks duplicate submission but preserves explanatory status. Do not render more than two high-emphasis buttons together. |
| Inputs | Visible label above control, helper/error below, no placeholder-only labels. 48 px minimum, clear focus ring ≥2 px, inline format hint, preserve input on validation/network error, keyboard/autofill by data type. Validate on blur and submit; summary + focus first invalid on submit. |
| Select / autocomplete | Searchable when >8 choices; show selected value and clear affordance; keyboard typeahead, `Escape`, `Enter`, screen-reader role. Business/branch selectors are explicit and scope visible. |
| Date and range | Locale-aware; expose presets and inclusive/exclusive boundaries; label timezone. Range defaults only when domain policy says so; don't silently change user's saved period. |
| Tables / list reports | Search pinned; up to 3 visible filters + More; chips removable; sortable columns with announced direction; server pagination/cursor and total count; sticky header; columns persisted per role; text left, numeric right, tabular figures; 48 px rows; row action menu; bulk toolbar only after selection. Compact layout converts to readable cards instead of horizontal scrolling. |
| Cards / KPI | Metric title, value, period/comparison and explanation; trend has text alternative. 3–5 equally weighted KPIs max before chart content. KPI click drills to filtered evidence, not a generic module. |
| Charts | 2–3 key visuals + actionable table per dashboard; max four series; direct labels when possible; no color-only distinctions; units/time zone and data freshness visible; accessible text/table equivalent; no animation on load when reduce motion. |
| Forms | One column below 840 px; two columns only when fields are semantically paired and content fits; sticky save/cancel at desktop, safe-area-aware bottom action on phone. Confirm destructive/high-value actions; show audit reason where required. |
| Dialog / sheet / page | Dialog for brief decision/confirmation; sheet for short contextual selection/edit on mobile; full page for multi-step, data-dense or linkable work. On desktop, sheets become bounded dialog/pane if content requires keyboard focus and persistence. Escape closes only if safe; unsaved edits warn. |
| Toast / snackbar | Success/error text names the completed action or recovery; avoid transient-only errors; no important status disappearing before assistive technology announces it. Undo available for reversible actions. |
| Empty/loading/error/offline | Skeleton follows final layout and is brief; empty (no data) differs from no results; error gives cause + retry/next step; offline shows cache freshness and queued writes; permission denied explains access path without revealing sensitive data. |
| Navigation | Selected state has semantic role; keyboard focus differs from selection; badge is named. Do not clip labels at 200% text scale. Breadcrumbs show hierarchy from page 2 onward, not a replacement for Back. |

## Responsive behavior (exact checkpoints requested)

| Width | Layout rules |
|---:|---|
| **375 px** | Compact: app-bar title + context menu; bottom bar max 5 destinations; one content column, page margin 16; KPI grid two columns only when labels/values fit, otherwise one; forms one column; modal sheets full-width with 16 px gutters; tables become cards; POS cart summary pinned at bottom with cart sheet; tap targets 48 px. |
| **768 px** | Medium: 72–80 px rail, one content pane, margin 24; forms one column by default and paired short fields may use two columns only with ≥320 px each; dashboard cards 2–3 columns based on actual constraints; list/detail stays stacked unless both panes retain readable width. |
| **1440 px** | Large: 248 px collapsible sidebar, content max-width 1440; list/detail 360–412 px + remaining details; forms 2 columns; dashboard 3–5 KPI tiles plus two-column main visual area; sticky table header and toolbar. |
| **≥1600 px** | Keep readable max content width; add inspector/preview pane only when user task benefits; no text stretching or decorative KPI expansion. |

These are content-width classes, not device labels. Respect split-screen, browser zoom, orientation and window resize. Flutter's adaptive guidance explicitly distinguishes fitting content from changing interaction models for available space [S2](./06_SOURCES.md#s2-flutter-adaptive-responsive).

## RTL and localization

- Use `EdgeInsetsDirectional`, `AlignmentDirectional`, `BorderDirectional`, `PositionedDirectional` and directional icons for logical leading/trailing.
- Mirror the navigation rail/sidebar edge, breadcrumb separators, back/forward affordances and progress order for Arabic. Preserve LTR spans for IDs, emails, phone numbers, Latin SKU and currency symbol/code as appropriate using `Directionality`/`Bidi`.
- Localize all UI, validation, tooltips, notifications, chart labels, CSV/PDF text and date/number/currency formatting. `lg` must select Luganda, not English.
- Test Arabic with mixed Arabic/Latin text, thousands/decimal separators and long translations, not just `Directionality` around a sample page.
- Use `Locale.fromSubtags` where script/region distinctions matter. Flutter's internationalization guidance describes locale delegates, formatting and default direction [S4](./06_SOURCES.md#s4-flutter-internationalization).

## Accessibility release checklist

- [ ] WCAG 2.2 AA text and non-text contrast; no meaning conveyed by color alone.
- [ ] Every actionable target has semantic name, role, value/state and 48×48 logical hit area.
- [ ] Keyboard tab order, visible focus, no trap, Escape/Back behavior; all functionality works without pointer.
- [ ] TalkBack and VoiceOver; web semantics and screen-reader announcements for async status.
- [ ] 200% text scale and 320 px viewport; no hidden content or horizontal scroll for primary tasks.
- [ ] Form label/error association; error summary, first-error focus and preserved field values.
- [ ] Charts have data summaries/tables; motion reduced; focus not obscured by sticky headers/bars.
- [ ] Arabic RTL visual and keyboard pass; locale-specific date, number, money and plural tests.
- [ ] Automated Flutter accessibility guideline tests + manual assistive-tech pass for each release family.

## Keep / fix / replace map

| Existing TMG item / original audit baseline | Phase 0 status and remaining work |
|---|---|
| `TmgColors` brand navy and semantic token names | **KEEP / PARTIAL:** retained in the central theme source; validate every foreground/background contrast pair and migrate remaining raw component colors. |
| `TmgDarkColors`, `TmgTheme.light/dark` | **IMPLEMENTED:** both light and dark themes are wired from `main.dart`; contrast and runtime theme-persistence certification remain. |
| `TmgSpacing`, radius and elevation values | **IMPLEMENTED AS TOKENS / PARTIAL MIGRATION:** tokens are in `app_theme.dart`; remaining component-specific spacing/elevation must be migrated incrementally. |
| Original `TmgType.caption=11`, `body=14`, `bodyLg=16` | **PARTIAL:** caption and KPI labels were raised to 12sp; body remains 14sp and bodyLg 16sp. Shell was checked at 200% scale, but all screens and financial/legal text still need review. |
| Original `TmgControlTokens.controlHeightMd=44` | **FIXED IN SHARED TOKENS:** medium control and button minimums are now 48dp. A full rendered-hit-target audit remains. |
| Two `TmgBreakpoints` definitions | **FIXED:** one canonical source remains at `lib/core/theme/tmg_breakpoints.dart`; shell tests cover 375, 768 and 1440 widths. Other breakpoints and screen-specific layouts remain unverified. |
| Root inline `ThemeData` in `main.dart` | **FIXED:** root supplies `TmgTheme.light/dark`; wider component migration and contrast review remain. |
| Original 224px sidebar threshold at 600 | **FIXED FOR SHELL:** mobile bar, tablet rail and collapsible desktop sidebar are in place. The rail currently extends through 1199px; desktop starts at 1200px, and collapse persistence is not implemented. |
| Original locale conversion `lg -> en` | **FIXED (coercion only):** selected `lg` is no longer rewritten to English. New shell strings in Luganda/Swahili still use English generated fallbacks and need translation. |

## Source mapping

- Material 3 navigation and accessible components: [S1](./06_SOURCES.md#s1-material-3-navigation-rail), [S3](./06_SOURCES.md#s3-flutter-accessibility), [S5](./06_SOURCES.md#s5-wcag-22).
- Adaptive layout, performance and i18n: [S2](./06_SOURCES.md#s2-flutter-adaptive-responsive), [S4](./06_SOURCES.md#s4-flutter-internationalization), [S6](./06_SOURCES.md#s6-flutter-performance).
- ERP/list pattern examples are cross-referenced to Shopify, Stripe and Odoo [S9–S12](./06_SOURCES.md#s9-shopify-pos).
- NN/g interaction principles: [S7](./06_SOURCES.md#s7-nng-heuristics), [S8](./06_SOURCES.md#s8-nng-recognition-recall), [S14](./06_SOURCES.md#s14-nng-complex-applications).
