# TMG BUILD STANDARD v1 - LAW FOR ALL WORK
Baseline: 61a97b2 | Audits 01-09 | Windows/Android/Web
Goal: system that does not break easily. Preserve -> Verify -> Fix -> Test -> Commit.

## 0. GOLDEN RULES (never break)
1. No fake success: no sample photo, demo OTP, simulated payment/notification in production path. Demo must be labelled DEMO and blocked from settling money.
2. No silent loss/duplication: every mutation has stable id + idempotencyKey. Retry = same result, never double money/stock.
3. Server is authority for money, roles, settlement. UI hiding a button is NOT security.
4. One ticket, one small commit. Analyze + targeted test pass before commit. Never commit red.
5. No rewrite of working module. Strangler: extract behind existing TmgStore API, keep routes/models.
6. PASS only with evidence: test output / runtime proof. Search match != working.

## 1. ARCHITECTURE (current flow, hardened)
UI (widget, render only) -> Store/Repository (only mutation boundary) -> Local (Hive) + Outbox -> Sync -> Firestore/Functions (authority)
- Widget: no File/Platform/Firestore/money maths. Call store method, show Result/error.
- Repository/store: validation, state machine, idempotency, audit log, enqueue sync atomically with local write.
- New feature: feature folder + model + store methods + test. Do NOT add logic in build()/initState() except load call with catch.
- Platform: dart:io/Process/File forbidden in web-reachable path unless kIsWeb guard BEFORE it. Test web open for every new screen.

## 2. DATA & MONEY
- IDs: client-generated UUID/stable deterministic id for retries. Never timestamp-only.
- Money: integer minor units in new code; legacy double only at display. Currency explicit, never mix.
- Ledger append-only: correction = reversal entry, never edit/delete history.
- Every record: id, businessId, branchId?, createdBy, createdAt, updatedAt, version/revision, syncState.
- Totals derived from source transactions. Dashboard/BI must reconcile: USD70 test.
- Stock: check-and-deduct atomically, never clamp negative to hide oversell.

## 3. STATE MACHINES
Order/job/payment: explicit enum + allowed transitions table. Illegal transition returns error, no partial write.
Example delivery: pending->assigned->pickedUp->delivered->settled; cancelled/failed terminal. Settled once only.

## 4. OFFLINE & SYNC
- Write local first + outbox entry in same operation; UI shows pending/synced/failed.
- Sync: ordered, exponential backoff, max retry then failed-visible, never infinite loop, never drop queue on restart.
- Conflict per type: money/stock/settlement = server-authoritative, reject+reconcile; profile text = version check. No blind last-write-wins for finance.
- Firestore transactions fail offline: offline path queues intent, server transaction on reconnect.

## 5. SECURITY (OWASP MASVS + Firebase)
- Default-deny Firestore/Storage rules; tenant+branch+role checked server-side; field allowlist, immutable owner/role/billing fields.
- No hardcoded admin email/PIN/secret; no PIN/password in message/log/screenshot. Hashed PIN, forced change, attempt limit, expiry.
- OTP: Random.secure, job-specific, hashed, expiry, attempt limit. No predictable fallback.
- Secrets in secure storage/keystore, not SharedPreferences/plain Hive. TLS only.
- Proof: genuine captured/uploaded file, bound to job+actor, hash+metadata stored.

## 6. UI STANDARD
Responsive: mobile stacked, tablet 2-col, desktop sidebar/grid. No overflow at 360px and 1366px.
Every screen: loading, empty, error, offline-pending states. Real images, not filename/placeholder.
Buttons: disabled while running (double-tap guard), error shown, success only after real result.

## 7. TEST GATE PER TICKET
Unit: happy + duplicate-retry + unauthorized + illegal-transition + offline-queue.
Widget: renders empty + data, no overflow.
Analyze touched files = No issues. Run related tests, paste last lines.
Release gate: cross-tenant reject, USD70 reconcile, offline restart sync once, Windows+Android+Web smoke.

## 8. WORKFLOW (our flow)
Audit/evidence -> ticket ID (DEL-001) -> inspect exact lines -> smallest fix -> test -> analyze -> commit "Area: fix (ID)" -> tick PASS/FAIL.
Order: P0 security/money/fake-proof first (ADM, DEL, RID, SUP, FIN), then sync, then features.
Forbidden: big-bang refactor, new package without need, changing model+UI+sync in one commit.

## 9. DEFINITION OF DONE
Works end-to-end, authorized, reconciles, retry-safe, offline-safe, responsive, recoverable, tested. Else = Half-Connected, say so.
