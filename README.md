# tmg_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Tenant identity and cloud access

- PIN sign-in remains local/offline access; it does not establish cloud identity.
- Cloud access requires a non-anonymous Firebase email identity with verified email.
- The Firebase project must have email/password authentication and verification
  email delivery enabled by its administrator; this repository does not change
  Firebase Console settings.
- New owner membership is created only by the `provisionTenantOwner` Cloud Function.
  The function assigns the owner role and permissions from the verified token.
- Configure the app's function endpoint at build time with
  `--dart-define=TMG_FUNCTIONS_BASE_URL=<function-base-url>`. No endpoint is
  embedded in application source.
- Existing tenants are not claimed or migrated automatically. Provisioning an
  existing tenant returns a conflict and requires a reviewed ownership-recovery
  process. Do not copy client-stored owner fields or workspace member lists into
  server-managed membership documents.
- If Firebase email/password sign-in or the provisioning endpoint is unavailable,
  local/offline workspace use remains available; cloud sync stays blocked.
- No production migration is included. Legacy ownership must be verified through
  an approved out-of-band process before a trusted administrator provisions a
  membership; client `ownerUid` and embedded member data are not migration proof.
- To roll back the new enrollment path, disable the provisioning endpoint or omit
  its build-time URL configuration. Keep verified-identity checks and
  default-deny tenant rules enabled; do not restore anonymous or client-asserted
  access.

The security emulator suite runs with `npm --prefix functions run test:security`.
It verifies verified-email provisioning, server-derived membership, tenant
isolation, branch scope, and rejection of client-supplied authority.
