# 02. Configuration & Safe Adjustments Playbook (How, Where & What Happens)

Use this guide whenever you or a team member wants to customize settings safely.

---

## Safe Customization Matrix (Low Risk)

| What You Want to Change | Exact File to Edit | What Happens When You Change It | Command to Apply & Publish |
| :--- | :--- | :--- | :--- |
| **Add or edit supported currencies** | `lib\core\utils\currency_service.dart` AND `apps\tmg_device_studio\lib\utils\global_telecom_and_currency.dart` | Appears immediately in currency pickers, POS, invoices, AI Copilot quotes, and Cyber-Cafe billing. | `flutter analyze` -> `flutter build web --release --no-wasm-dry-run` -> `firebase deploy --only hosting` |
| **Change landing page phone, email, or marketing copy** | `web\index.html` AND `lib\features\authentication\auth_gate_screen.dart` | Updates Google SEO metadata and public landing page contact details on `tmgbusinessconsulting.com`. | `flutter build web --release --no-wasm-dry-run` -> `firebase deploy --only hosting` |
| **Update app version & trigger client auto-refresh** | `version.json` AND `web\version.json` (`version` & `build_number`) | Every browser visiting `tmgbusinessconsulting.com` automatically clears stale static cache and loads the new version without losing user data. | Copy to `build\web\version.json` -> `firebase deploy --only hosting` |
| **Add a new phone/laptop brand checklist in Device Studio** | `apps\tmg_device_studio\lib\main.dart` (`_oemTemplates` & USB keyword detector) | Adds the brand to the OEM dropdown and auto-selects its 5 hardware gates when plugged into USB. | `cd apps\tmg_device_studio` -> `flutter analyze` -> `flutter build windows --release` |
| **Publish new downloadable Windows `.exe` & Android `.apk`/`.aab`** | Git Release Tag (`v5.6.2`, `v5.7.0`, etc.) | GitHub Actions builds signed Android & Windows installers and attaches them to `/releases/latest` (which the landing page buttons download automatically). | `git tag v5.6.2 -m "Release v5.6.2"` -> `git push origin v5.6.2` |
| **Provision a new Device Studio repair station** | Main App (`tmgbusinessconsulting.com` -> Device Intelligence) | Generates a cryptographically bound `station.json` file for that technician PC. | Paste `station.json` into `TMG Device Studio` -> **Bind station.json** |
