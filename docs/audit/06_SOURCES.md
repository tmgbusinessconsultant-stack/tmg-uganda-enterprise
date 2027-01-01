# External Sources

**Access date recorded:** 2027-01-01 (date supplied in the workspace conversation). Browser fetches were used for the sources below. Some pages have their own publication/review/update dates shown. Competitor pages document advertised capabilities; they are not independent validation or proof that the capability applies in TMG's launch market.

## Design and engineering sources

### S1 — Material 3 navigation rail

- URL: https://m3.material.io/components/navigation-rail/guidelines
- Retrieved page metadata: M3 says navigation rails support switching views on mid-sized devices and can contain 3–7 destinations.
- Supports: tablet navigation rail rather than a full desktop sidebar or crowded phone bottom bar.

### S2 — Flutter adaptive and responsive design

- URL: https://docs.flutter.dev/ui/adaptive-responsive
- Page reports Flutter 3.50 documentation, last updated 2026-05-05.
- Supports: adapt to available window size and input model; responsive layout fits, adaptive design keeps interaction usable.

### S3 — Flutter accessibility

- URL: https://docs.flutter.dev/ui/accessibility
- Page reports Flutter 3.50 documentation, last updated 2026-07-31.
- Supports: screen-reader checks, contrast, scale factors, error recovery, and 48×48 logical-pixel tap target recommendation. That recommendation is distinct from WCAG 2.2's 24 CSS-pixel minimum criterion and exceptions.

### S4 — Flutter internationalization

- URL: https://docs.flutter.dev/ui/internationalization
- Page reports Flutter 3.50 documentation, last updated 2026-05-05.
- Supports: locale delegates, supported locale configuration, locale-aware messages and default text direction / RTL behavior.

### S5 — W3C WCAG 2.2 Quick Reference

- URL: https://www.w3.org/WAI/WCAG22/quickref/
- Supports: accessibility success criteria, text alternatives, keyboard, contrast, target size, focus, error identification and other WCAG 2.2 requirements. TMG specifies AA checks; actual conformance requires criterion-by-criterion evaluation.

### S6 — Flutter performance best practices

- URL: https://docs.flutter.dev/perf/best-practices
- Page reports Flutter 3.50 documentation; web fetch returned current guidance on avoiding expensive build work, splitting large widgets, minimizing unnecessary opacity/clipping and lazy list/grid construction.
- Supports: profiling before declaring hotspots, minimizing rebuild work, list virtualization and web bundle/performance evaluation.

## UX research

### S7 — Nielsen Norman Group: 10 Usability Heuristics for User Interface Design

- URL: https://www.nngroup.com/articles/ten-usability-heuristics/
- Original article 1994; last reviewed 2024-01-30.
- Supports: visible status, real-world language, user control/freedom, consistency, error prevention/recovery, recognition over recall and help.

### S8 — Nielsen Norman Group: Memory Recognition and Recall in User Interfaces

- URL: https://www.nngroup.com/articles/recognition-and-recall/
- Published 2024-01-15.
- Supports: searchable commands, contextual choices, recent/pinned destinations and visible state rather than relying on users to remember hidden navigation.

### S14 — Nielsen Norman Group: 8 Design Guidelines for Complex Applications

- URL: https://www.nngroup.com/articles/complex-application-design/
- Published 2020-11-08.
- Supports: safe learning by doing, flexible pathways, reducing clutter without reducing capability, coordinating tools/workspaces and making important information salient.

## Public product patterns

### S9 — Shopify POS features

- URL: https://www.shopify.com/pos/features
- Retrieved page describes POS workflows including multi-location stock, staff roles and PINs, manager approvals, refunds, drafts, receiving/transfers, scanning, customer lookup and reports.
- Supports: treating checkout, orders, stock, staff permission and customer workflows as coordinated capabilities, not isolated decorative dashboards.

### S10 — Stripe Dashboard documentation

- URL: https://docs.stripe.com/dashboard/basics
- Retrieved page explains home analytics/alerts, primary sidebar destinations, resource search, team access, transactions and reporting, recent/pinned shortcuts and billing.
- Supports: stable navigation, global search, actionable alerts, clear payments/balances/reporting areas, pinned/recent destinations.

### S11 — Square for Retail capabilities

- URL: https://squareup.com/us/en/retail/capabilities
- Retrieved page describes advertised offline payments, refunds/exchanges, real-time inventory across locations, barcode stock counts, purchase orders, inventory alerts and performance reporting.
- Supports: offline/task workflows, recovery, multi-location inventory and performance insight as expected POS/retail capabilities. Availability and terms vary by market.

### S12 — Odoo 18 access rights documentation

- URL: https://www.odoo.com/documentation/18.0/applications/general/users/access_rights.html
- Retrieved page distinguishes per-model access rights from record rules and advises testing changes against intended users.
- Supports: separating role capability from record/tenant scope and proving authorization with tests.

### S13 — Linear product / integrations / automation overview

- URL: https://linear.app/
- Retrieved page describes a hierarchy of issues/projects/initiatives, integrations, API/platform and scheduled/triggered automation.
- Supports: structured work navigation, integration surfaces and automation with a visible work model. It is not evidence that TMG should copy Linear's product semantics.

## Source access limitations

- A first guessed M3 layout overview URL returned 404; no recommendations in this build bible depend on that failed URL. M3 navigation-rail guidelines were fetched successfully.
- Attempts to fetch NN/g's guessed dashboard-design path, Linear keyboard shortcut path, Notion's guessed guide and Toast's guessed docs path did not return usable content. They are **not cited as evidence**. The report therefore cites only sources actually retrieved and usable.
- The fetched pages establish standards and public product descriptions, not TMG's customer preferences. Validate navigation and terminology with interviews/usability testing in TMG's target countries before finalizing.
