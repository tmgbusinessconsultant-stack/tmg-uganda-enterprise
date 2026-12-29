# TMG UX Standards Audit
## Dialog/Input (123 showDialog, 117 AlertDialog, 49 bottom sheets, 455 TextField, 0 TextFormField, 563 InputDecoration, 128 Dropdown)
- [ ] One TmgDialog: radius/padding/title/icon, Cancel left + primary right, destructive red, barrier rules, scrollable, keyboard inset
- [ ] One TmgInput: label/hint/helper/error, prefix icon, keyboardType, formatters, validation, autofocus only first field, obscure+toggle for PIN/password
- [ ] Dropdown/date/phone/money inputs standardized (only 1 showDatePicker in app)
- [ ] Migrate worst files first: personal(22/26), auth_gate(19/26), worker_terminal(14/20), delivery_fleet(14/15), boss(12/14)
## Messaging (402 SnackBar/214 show, 294 WhatsApp, 99 SMS, 257 notification, inbox only 8, unread 20, toast 0)
- [ ] One TmgMessenger: success/info/warning/error, icon+action(undo/retry), duration, queue/dedupe, floating rounded
- [ ] Notification center: unread badge, mark read/all, deep-link target, empty state, categories
- [ ] Chat (tmg_chat_box 1056 lines): sent/delivered/read, retry failed, typing, attachment, timestamp grouping
- [ ] WhatsApp/SMS: template preview, consent/opt-out, phone normalization, fallback if app missing, log sent
- [ ] Touch targets min 48dp (worker POS header icons 36px)
- NOTE: files CRLF, use regex replaces not literal newline

## Text Standard v1 (Material3 floor + Polaris density)
Caption11/500 Label12/600 BodySm13 Body14 BodyLg16 Title16/700 TitleLg20/700 Headline24/800 Display32/800
No .5 sizes. Nothing <11. Sentence case, caps=badges only. Money tabular. LineHeight 1.35-1.5. Survive 200% scale.
Migration map: 8-10.5->11, 11/11.5->12, 12/12.5->13, 13/13.5->14, 14/15->14/16 by role, 16/17->16, 18->20, 20+->24/32
- EXCEPTION: print/PDF pw.TextStyle 8-10pt physical, excluded from screen text standard
- EXCEPTION: logo wordmarkFontSize brand scaling
- Weights: 400 body, 500 caption, 600 label, 700 title/button, 800 headline/KPI, 900 brand/display only. No FontWeight.bold/normal aliases.
- Hierarchy: default text NO weight (400). Bold reserved title/button/money. Audit per screen in flow.
- Money: CurrencyService.format only. Zero-decimal EA (UGX/KES/TZS/RWF/SSP) suffix '5,000 UGX', others prefix 'USD 19.50'. Thousands separators always.

## REGISTRY (38)
CORE(17): Text[DONE] Color Spacing Radius Elevation Icon Motion Feedback[WIP] Forms Buttons Money/Date[WIP] Empty/Loading/Error Accessibility Navigation Cards/Lists Dialogs/Sheets Brand
COMPONENT(13 by usage): Card1001 TextField457 Chip316 ListTile224 Switch198 Dropdown128 Badge128 Tooltip119 AlertDialog118 Divider109 BottomSheet49 Progress50 Checkbox/Radio/Slider45
SPECIAL(8): POS-terminal Print/Receipt-PDF AI-generation Marketing-creative Auth/PIN-security Offline/Sync-status i18n/RTL Charts/Data-viz
NOT needed: DataTable0 Stepper0 SearchBar0 (use List+SearchField standard)
Priority: Card > Input > Chip > Feedback(408 SnackBar raw!) > Dialog

- Spacing 4pt grid: 2,4,8,12,16,20,24,32,40,48. Radius: 4,8,12,16,20,999pill.
- Color: semantic aliases only (brand/positive/negative/warning/info/surface/background/textPrimary/textSecondary/border/disabled/onBrand). Raw hex exception: charts, marketing creative, brand gradients.
- Icon: 14 caption, 16 inline, 20 action/default, 24 nav/header, 32 feature, 48 empty-state. Touch target min 44.
- Icon research: M3 filled=selected/outlined=inactive, HIG no mixing in nav, Carbon 16/20/24/32, NN/g label icon-buttons except universal, WCAG 44 target 3:1 contrast.
- Icon FINAL (M3/HIG/Carbon/NNg/WCAG): outlined family only, filled=selected only, no rounded mixing. Sizes 16/20/24/32/48, 24 default. Label visible except home/search/print/back/close. IconButton needs tooltip+44 target. Contrast 3:1 min, 4.5:1 paired text.
- Icon role-split (92 rounded, no outlined variant for many): outlined=action/nav/input, rounded=feature/status tile only, filled=selected. Never mix families in same row/list/nav.
- Buttons (M3/Carbon/Polaris): Filled=primary ONE per screen/dialog, Tonal=near-peer, Outlined=secondary/cancel-pair, Text=dismissive, Elevated=busy-bg only, Danger=red low prominence until confirm dialog. Verb+noun label, sentence case, 48 target, loading disables+spinner, order dismissive-left primary-right.
- Forms (GOV.UK/NNg/M3): visible label always, hint=example only, helperText=format rule, errorText inline at field verb-first (Enter a quantity above zero) never SnackBar-only, validate submit/blur, never clear input, mark (optional), keyboardType+autofill always, single column, 16 field gap.
- Feedback (M3/Carbon): inline=field/section error persist, snackbar=transient success/info 4s error 6s+Retry, banner=persistent system (offline), dialog=decision/destructive only. One snackbar, max 1 action, past-tense object+outcome, never critical-only in snackbar, TmgMessenger only no raw SnackBar.
- EXCEPTION pdf pw.FontWeight normal/bold only, never wNNN. Migrations must exclude package:pdf files.
- Cards (M3/Polaris): outlined flat default white r12 border elevation0, filled tonal for nested grouping, elevated hero only. One topic/one primary action per card, no card-in-card (use filled block), no shape/elevation override, padding 16 (12 dense), gap 12, homogeneous rows = list not cards, whole-card tap XOR inner buttons.
- Chips/Badges (M3/Polaris): Choice/Filter=select, Action=assist, Input=removable entered, generic Chip for status BANNED use TmgStatusBadge. Badge tones neutral/info/success/warning/critical, 1-2 words past-tense, tint bg + dark text + optional icon, never color alone, never tappable-looking.
- Lists/Tables (M3/Polaris): 1-line 56 2-line 72 3-line 88, consistent leading/trailing slots, logical sort default. Divider inset (align headline) within group, full-bleed between sections, never divider+card both, never after last. Table=compare columns numeric right-align tabular, list=find+act object, >50 paginate, bulk=verb+noun, count shown (Showing N).
- Search/Filter/Sort: search=name it (Search invoices... scope hint, clear X, debounce 300ms, query persists), filter=narrow (OR within facet AND across, applied=removable chips+Clear all+count N of M, zero-result names culprit), sort=order (separate from filter, label active). Never hidden active filter, preserve on back, no-results != empty.
- States: every data view loading/content/empty/error/no-permission. Loading <200ms none, 200ms-5s circular centered or linear top-edge (one per group, never blank flash empty), >5s determinate+label, refresh keeps old content. Empty genres: first-use=benefit+Create, no-results=quote query+Clear filters, cleared=celebrate, error=what+Retry (never No data), no-permission=who to ask. One primary action.
- Dates: known date (DOB/expiry)=typed, near date=calendar, report range=presets first (Today/7d/30d/This month/Last month/Custom) + resolved dates shown. Display 28 Dec 2026 never ambiguous numeric, store ISO, range one control end>=start, min/max disable not reject, default today/sensible, timezone org.
- Menus/Select: menu=actions verbs (overflow, destructive last red separated), select=value nouns. 2-5 options show all (segmented/radio/chips), 5-15 dropdown, >15 searchable combobox/sheet. Label noun not Select X, sensible default, selected check not color only, max 1 submenu level, never menu for 1 item/navigation.
- Navigation (M3): compact<600 NavigationBar 3-5, medium+ Rail 3-7 same destinations/order/icons, drawer 7+ only, never bar+rail together, labels always, filled icon+pill active, preserve per-destination state, reselect=pop to root. Tabs=related views inside destination (2-6 fixed, scrollable if long labels), noun labels, count badge ok, never top-level nav, never action tab.
- AppBar/FAB (M3): small app bar title=noun screen/object, back on pushed, max 2-3 icon actions + overflow, tonal fill on scroll not shadow. FAB one per screen constructive primary only (Create), extended with label when icon ambiguous, bottom-end above nav, never destructive/minor/navigation, FAB XOR filled primary same action.
- IconButtons: tooltip REQUIRED (=accessible name, action+object e.g. Delete invoice), 48 target, standard default filled/tonal selected toggle only, universal icons only icon-only (search/close/back/add/more) else label it, badge count in tooltip. Tooltip plain few words, never critical info (no hover on touch).
- Dialogs/Sheets: dialog=must decide now irreversible/blocking, max 2 actions Cancel+verb (never OK/Yes), title question/consequence, destructive red + not scrim-dismissable, reversible=Undo snackbar no dialog. Sheet=contextual choices/picker/1-3 fields, drag handle, swipe/scrim dismiss unless dirty. >3 fields/multi-step=full screen. Never stacked dialogs, never auto-open promo.
- Selection: Switch=instant no Save, Checkbox=form/multi/agree, Radio=exactly one 2-6 visible with default, Segmented=view mode 2-5, Slider=approximate range + value label (never money/precise, pair numeric field). Whole row tappable 48, positive label (Enable X not Disable), disabled explains why.
- Wizard: only >10 fields/branching/dependent, 3-5 named steps Step N of M + bar, one topic/step, validate on Continue, Back preserves, completed tappable, draft autosave+resume, review step with Change links, final verb button, success screen next action. Onboarding skippable, teach by doing not carousel.
- Charts/KPI: question picks form (trend line, compare sorted bar, share stacked bar pie<=3, exact table). Bars start 0, no dual axis/3D, max 4 series direct labels, grey context one accent red/green meaning only. KPI=label+value+delta arrow+vs period+updated time, tap drills to detail, partial period marked, empty per widget not whole page.
- Money/Numbers: one formatter only, grouping 1,234,567.89, currency code/symbol per org setting never hardcoded USD/QAR, 2dp money 0dp counts, compact 1.2M KPI only exact in detail, tabular figures, negative -1,200.00 (accounting () reports), percent 1dp, zero as 0.00 not dash in totals.
- Images/Avatars: avatar initials fallback deterministic color, sizes 24/32/40, image loading placeholder same size (no layout shift) error=initials/icon never broken, product thumb square cover, decorative no semantics informative labelled, never stretch.
- Responsive (M3): compact<600 margin16 1pane, medium600-839 margin24, expanded840+ list-detail/supporting pane, large1200+ cap content 1040. Layout by window not device, no fixed heights clipping text.
- Accessibility WCAG2.2AA: text 4.5:1 large/UI 3:1, target 48, text scale 200% no clip, color never alone, every control named, focus visible not obscured, drag has tap alternative, landscape works, reduced motion respected.
- Motion (M3): purpose only feedback/orientation, durations 100 micro 200 small 300 medium 400 sheet/dialog 450 page, enter decelerate exit accelerate faster, standard curve on-screen, no bounce enterprise, no stagger >5 items, reduced-motion crossfade.
- Dark/i18n: light-only currently, NO new hardcoded white/black (blocks dark), color roles paired onX. RTL start/end not left/right, mirror directional icons only, numbers/dates locale, text expands 30% Arabic, plurals via l10n not concatenation.
- Offline: quiet persistent banner debounced, saved-on-device != synced (per-item Pending badge), freshness Updated HH:mm, queue count visible, only disable truly online actions with reason, conflict never silent overwrite, payment/approval never queued as done.
- Content: sentence case, verb+noun buttons, plain words (use not utilize), no please/sorry/oops, errors what+why+fix, confirmations name object+consequence, headings front-load keyword, numbers not words.
