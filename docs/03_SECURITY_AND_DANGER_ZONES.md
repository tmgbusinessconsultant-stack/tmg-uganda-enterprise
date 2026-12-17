# 03. Critical Core & Danger Zones (What Must Not Be Modified Carelessly)

This file classifies the **most important** and **most dangerous** parts of the codebase so no accidental edit breaks customer data, financial accuracy, or security.

---

## Tier 1 — EXTREME DANGER (Security, Money & Tenant Isolation)
Never edit these files casually or bypass their checks:

1. **`firestore.rules` (535 lines — Multi-Tenant Database Firewall)**
   - **WHY It Is Critical:** Enforces strict tenant isolation (`businesses/{businessId}`), role permissions (`members/{memberUid}`), and default-deny rules (`Line 531: match /{document=**} { allow read, write: if false; }`).
   - **WHAT HAPPENS IF BROKEN:** Weakening a rule can expose one company's financial records to another tenant, or lock all users out of their businesses immediately.
   - **Rule:** Always run `npm --prefix functions run test:security` before deploying `firebase deploy --only firestore:rules`.

2. **`functions\index.js` (1,844 lines — Server Authority & Owner Provisioning)**
   - **WHY It Is Critical:** Controls `provisionTenantOwner`, server-side role assignments, subscription enforcement, and webhook verification.
   - **WHAT HAPPENS IF BROKEN:** New businesses cannot be created, or privilege-escalation vulnerabilities could be introduced.

3. **`render-backend\server.js` (1,865 lines — AI Gateway, Station Auth & Public QR Portals)**
   - **WHY It Is Critical:** Protects your `GEMINI_API_KEY` on the server, verifies Firebase Bearer tokens on `/api/ai-proxy`, and serves public QR verification pages (`/verify/:certificateId` and `/receipt/:receiptNumber`).
   - **WHAT HAPPENS IF BROKEN:** AI requests fail or expose secrets, and printed QR codes on customer receipts/certificates stop resolving.

4. **`lib\core\ontology\money.dart` & `lib\core\utils\currency_service.dart` (Minor-Unit Financial Precision)**
   - **WHY It Is Critical:** Handles integer minor-unit rounding (`UGX`/`KES` zero-decimal vs `USD`/`QAR` 2-decimal) and FX conversion provenance.
   - **WHAT HAPPENS IF BROKEN:** Causes penny/shilling rounding drift in double-entry accounting, POS totals, and tax reports.

---

## Tier 2 — HIGH IMPORTANCE (Executive Math & Platform Configuration)
Edit only with full unit-test verification (`flutter test`):

1. **`lib\services\enterprise\enterprise_p2_engine.dart` & `lib\services\analytics\forecast_engine.dart`**
   - **WHY Important:** Computes Gross Revenue, Operating Profit, True Net Profit, 30-Day Forecasts, and Unified Confidence Scores (`67%`) across the Boss Dashboard and exports.
2. **`lib\firebase_options.dart`, `firebase.json`, & `.firebaserc`**
   - **WHY Important:** Binds the app to Firebase project `tmg-uganda-enterprise` and sets caching headers (`no-cache` on `index.html` and `version.json`). Changing `Cache-Control` on `version.json` will break automatic client updates.
3. **`windows\CMakeLists.txt` & `.github\workflows\ci_release.yml`**
   - **WHY Important:** Contains the MSVC 14.52+ (`_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`) build flag required for Windows .exe compilation on GitHub Actions. Removing this flag will break Windows release builds.

---

## Tier 3 — MEDIUM IMPORTANCE (Do Not Delete, Do Not Rename Casually)

1. **`apps\tmg_device_studio\lib\utils\global_telecom_and_currency.dart`**
   - **WHY:** Single source of truth for 23 currencies + 190+ ITU phone country codes. Device Studio + AI Desk + Cafe all depend on it. Deleting it breaks Tab 5 + Desk lookup.
2. **`apps\tmg_device_studio\lib\widgets\intelligence_command_center.dart` + `ai_omnichannel_desk.dart`**
   - **WHY:** Live telemetry, DNS/phone probes, Wi-Fi inspector, 6-source federated lookup. Edits here must pass `flutter analyze --fatal-infos` + `flutter test` before push.
3. **`version.json` + `web\version.json`**
   - **WHY:** Drives client auto-refresh. Never set a lower version than production.

---

## Recovery Rule — NEVER PUSH BROKEN FILES

1. Before any push: `flutter analyze --fatal-infos --no-pub` must say `No issues found!`
2. Then: `flutter test` must say `All tests passed!`
3. If either fails — **DO NOT PUSH.** Fix first, re-run, then push.
4. For docs-only changes (this folder), verify the 3 files exist and are non-empty before push.
