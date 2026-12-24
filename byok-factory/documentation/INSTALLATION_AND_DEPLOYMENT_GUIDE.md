# TMG AI Marketing Studio & Document Suite — BYOK Installation Guide

## 1. Separated Configuration Architecture
- **Client Public Config (`templates/client_config.env.example`)**: Passed at build time via `--dart-define-from-file=client_config.env` (`APP_BRAND_NAME`, `APP_BUNDLE_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_WEB_API_KEY`, `TMG_FUNCTIONS_BASE_URL`).
- **Server-Only Secrets (`templates/server_secrets.env.example`)**: Configured strictly as environment variables on your cloud backend host (`GEMINI_API_KEY`, `FIREBASE_SERVICE_ACCOUNT_JSON`, `LICENSE_SIGNING_PRIVATE_KEY`). Never bundle server secrets into Flutter client artifacts.

## 2. Deployment Steps
1. Create your own Firebase project and deploy `firestore.rules` (`firebase deploy --only firestore:rules`).
2. Run `flutterfire configure` in the exported kit directory to generate your own `lib/firebase_options.dart`.
3. Deploy `render-backend/` to your own cloud host (Render, Cloud Run, or Railway) with `server_secrets.env` variables configured.
4. Build your branded client with `--dart-define-from-file=client_config.env`.
