# TMG Design System Specification

## Basis and evidence

The app already defines executive colors, type and spacing in [app_theme.dart](../../lib/core/theme/app_theme.dart#L7), a material light/dark theme helper in the same file, a separate `ThemeData` in [main.dart](../../lib/main.dart#L187), and two competing breakpoint classes in [core/tmg_breakpoints.dart](../../lib/core/tmg_breakpoints.dart#L1) and [core/theme/tmg_breakpoints.dart](../../lib/core/theme/tmg_breakpoints.dart#L1). Keep the named token vocabulary and M3 direction; remove parallel sources only as a planned migration, not in this audit.

Recommendations are grounded in current Material 3, Flutter adaptive/accessibility/performance/internationalization guidance and WCAG 2.2 [S1–S6](./06_SOURCES.md). Exact values below are proposed TMG product tokens, not claims that the sources prescribe those exact values.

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

| Existing TMG item | Decision |
|---|---|
| `TmgColors` brand navy and semantic token names | **Keep**, validate all foreground/background pairs and move usages to `ColorScheme`. |
| `TmgDarkColors`, `TmgTheme.light/dark` | **Keep concept; wire into root**. Currently `main.dart` defines an independent light theme; theme dark is not visibly passed into root. |
| `TmgSpacing` values | **Keep** 4/8/12/16/24/32/40/48; replace inconsistent ad hoc padding gradually. |
| `TmgType.caption=11`, `body=14`, `bodyLg=16` | **Fix**: body 16 as default for forms/accessibility; 11 only secondary; scale text adaptively. |
| `TmgControlTokens.controlHeightMd=44` | **Replace with 48 minimum** and ensure enclosing icon buttons/hit boxes meet 48×48. |
| Two `TmgBreakpoints` definitions | **Replace with one canonical width-class contract** and test at 375/600/768/840/1200/1440/1600. |
| Root inline `ThemeData` in `main.dart` | **Replace progressively** with `TmgTheme.light/dark` and semantic component themes, no divergent colors. |
| Existing 224 px sidebar threshold at 600 | **Fix** to compact/nav bar, tablet rail, desktop expanded/collapsible sidebar. |
| Locale conversion `lg -> en` in main shell | **Fix P1** before claiming Luganda support. |

## Source mapping

- Material 3 navigation and accessible components: [S1](./06_SOURCES.md#s1-material-3-navigation-rail), [S3](./06_SOURCES.md#s3-flutter-accessibility), [S5](./06_SOURCES.md#s5-wcag-22).
- Adaptive layout, performance and i18n: [S2](./06_SOURCES.md#s2-flutter-adaptive-responsive), [S4](./06_SOURCES.md#s4-flutter-internationalization), [S6](./06_SOURCES.md#s6-flutter-performance).
- ERP/list pattern examples are cross-referenced to Shopify, Stripe and Odoo [S9–S12](./06_SOURCES.md#s9-shopify-pos).
- NN/g interaction principles: [S7](./06_SOURCES.md#s7-nng-heuristics), [S8](./06_SOURCES.md#s8-nng-recognition-recall), [S14](./06_SOURCES.md#s14-nng-complex-applications).
