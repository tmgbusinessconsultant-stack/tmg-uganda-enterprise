# TMG Working Rules

## Learn before touching
- Before any task, read `docs/audit/CHANGELOG.md`, `docs/audit/05_BUILD_ROADMAP.md` (next starting point), and the audit section for the area you will touch.
- Inspect existing code for the feature: screen, store methods, models, services, tests, l10n. Reuse existing patterns; never create a parallel competing system.
- Before editing, list: files you will touch, why each, what existing behavior must be preserved. Wait for my approval on large changes (over 5 files or over 300 lines).

## See what you are doing
- After building, verify visually where possible: run the app or widget tests at 375x812, 768x1024, 1440x900, Arabic RTL, 200% text scale. Report what you actually saw/measured, never claim visual success from code reading alone.
- If you cannot run/see something, say UNVERIFIED explicitly.

## Visual learning loop
1. Run the app in VS Code with `flutter run -d chrome` in debug mode. Use VS Code Run and Debug / Dart DevTools to inspect the widget tree, layout explorer, and console errors while it runs.
2. Capture screenshots at 1440x900 desktop, 768x1024 tablet, and 375x812 mobile; light and dark; English and Arabic RTL. Use golden/widget screenshot tests (`flutter test --update-goldens`) or browser capture, and save PNGs to `docs/audit/screenshots/phase0/` with clear names such as `desktop-dark-en.png`.
3. Open and inspect every captured screenshot. Record what is actually visible: invisible text, blank controls, duplication, cut-off lists, contrast failures, and overflow stripes. Compare against `docs/audit/03_DESIGN_SYSTEM_SPEC.md`.
4. Fix one defect at a time, recapture the same screenshot, and inspect it again. Never report that it looks good without viewing the image.
5. Learn the app by using it: click shell controls (collapse, search/Ctrl+K, bell, AI, language, theme, business switcher, profile), navigate three destinations, resize the window live, and record debug-console errors/exceptions.
6. If screenshot capture/view is unavailable, state **UNVERIFIED** and produce golden test images for the product owner to inspect. Never fake visual verification.

## Explain to me
- I am the product owner learning the code. Explain every change in plain language: what changed, why, what could break, how you proved it works. No unexplained jargon; define technical terms in one line when first used.

## Correctness rules
- No fake/demo data in production paths, no hardcoded business/branch/user IDs, no hardcoded user-facing strings (l10n en+ar minimum, mark lg/sw TODO).
- Money: integer minor units, never double for new money code. Payment pending is never shown as paid.
- Permissions: UI hiding is not authorization; use existing RBAC/store policy, never invent role strings.
- No silent catch blocks. Errors become typed results, audit log, or user-safe message.
- Offline: every write must state its sync/conflict behavior.

## Proof before done
- dart format touched files, flutter analyze clean, run targeted tests, and for shell/theme/store/routing changes run the FULL suite (flutter test --timeout 120s) because those are global.
- Never weaken, delete, or skip a test to make it pass. Fix root cause. Report exact pass/skip/fail counts.
- A screen is done only with: responsive 3 breakpoints zero overflow, loading/empty/error/offline/permission states, RTL, 48dp targets, semantics, tests green.

## Audit memory
- Before finishing any build session: append docs/audit/CHANGELOG.md (date, phase, files, tests with counts, unverified items), update status in docs/audit/00_TMG_WORLD_CLASS_AUDIT.md and next starting point in 05_BUILD_ROADMAP.md. Preserve original findings; append status, never rewrite history.
- Never rebuild what CHANGELOG marks done. Start from roadmap next starting point.

## Git
- Never commit or push unless I say so. End each session with git status --short and git diff --stat.
- Work phase by phase from the roadmap. Do not start next phase early.
