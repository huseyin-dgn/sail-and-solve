# GC-33-FIX candidate — review and validate before accepting

2026-12-05 follow-up: this is the original patch-authoring handoff. Actual local
validation, added connections, current acceptance and remaining software/external
blockers are recorded in [GC33_FIX_COMPLETION.md](GC33_FIX_COMPLETION.md).
The original NOT RUN statements below describe the patch authoring environment,
not the subsequent local verification. Do not infer production readiness.

Base: `develop`, `eae661da8dd7c4099d4b9720a64f97f5f0d5efaa`.
This patch is a static source review deliverable, not a tested release. The
previous 11 PASS / 8 PARTIAL / 1 BLOCKED matrix remains historical. It must not
be upgraded based on the presence of this file or on a successful `git apply`.

## Changes

- Rewarded flow keeps one issued nonce per presentation attempt, fences late
  callbacks, and serializes refresh. Definitive server states clear pending
  metadata. An issued but unpresented intent after a crash is intentionally not
  replayed; it must resolve or expire. No client callback grants credits.
- Native reward adapter reserves its in-flight slot before awaiting consent.
  Native purchase adapter requires a listener, rejects failed checkout launch,
  and reports native purchased/restored events as pending until durable fulfillment
  and completion. It uses a bounded hash-only delivery cache, whose eviction requires server
  re-verification rather than blocking all future purchases.
- Play verification validates account/SKU/environment before pending or cancel
  signals. A single-unit refunded purchase cannot create a new grant. Canceled
  tokens cannot cancel a different pending intent. Existing consumed-token and
  grant-before-consume protections remain.
- Migration 015 adds an immutable, owner/intent-bound encrypted Play token
  journal. The server persists a verified token before grant. AES-256-GCM uses
  the existing PointyCastle dependency, random 96-bit nonce and associated data
  containing owner, intent, identity and key ID. Only service RPCs may bind/load.
  A reconstructed fulfillment instance can explicitly resume an exact intent.
  This is test-environment orchestration only, not a deployed reconciliation
  worker. No production key, new dependency, paid product or live route is added.
- Ad status is available to its verified owner. Expiry closes a still-pending
  record under the financial owner lock; a committed record is not replaced.
  New runtime ad intents are explicitly unavailable. No SSV callback route or
  provider test-credit endpoint is exposed by the runtime.
- The existing daily intent cutoff uses UTC. Existing financial capacity and
  immutable receipt limits remain fail-closed; no identity eviction or DB reset.
- CI adds workspace contract/content/tool and isolated server crypto tests;
  mobile concurrency is 2. Key-file ignores are expanded. Actual SQL/API/SDK
  integration still requires the local setup below.

## Validation — NOT RUN in the patch authoring environment

The authoring environment has no Dart/Flutter SDK, local Supabase, Android or
Apple device. Do not report PASS before running the relevant checks. The patch
was constructed against source from the specified GitHub commit. Do not run
real provider requests or use real credentials. Keep all real monetization off.

From the repository root in PowerShell, after `git apply --check` and `git apply`:

```powershell
$dart = 'C:\dev\flutter\bin\dart.bat'
$flutter = 'C:\dev\flutter\bin\flutter.bat'
& $flutter pub get
# Use existing isolated local DB, migrate additively, never reset.
& .\tools\start_local_backend.ps1
Push-Location apps/game_server
& $dart test test/play_token_cipher_test.dart test/provider_lifecycle_unit_test.dart --concurrency 1
& $dart test test/provider_verification_test.dart test/local_economy_test.dart --concurrency 1 --timeout 60s
Pop-Location
Get-Content supabase/tests/play_token_rls.sql -Raw | docker exec -i supabase_db_sail-solve-gc29 psql -U postgres -d postgres -v ON_ERROR_STOP=1
Get-Content supabase/tests/economy_rls.sql -Raw | docker exec -i supabase_db_sail-solve-gc29 psql -U postgres -d postgres -v ON_ERROR_STOP=1
Push-Location apps/mobile
& $flutter test test/monetization_flow_test.dart test/store_test.dart test/store_widget_test.dart --concurrency 2
Pop-Location
& $dart analyze --fatal-infos
# Format only changed Dart files; inspect changes and run affected suites.
git diff --check
```

Then run affected server/mobile regressions, real store/cloud integration,
Android debug/Web release and Docker build/restart sequentially. Keep the
existing 45 asset hashes unchanged. Do not repeat unrelated historical audits.
The existing local fixture requires `.local/supabase-status.json`; do not print
it or any credential. The old test ledger has finite capacity; stop and report
if it is full, do not delete receipts. Review pgtap output for assertion failures
rather than relying only on psql's process exit code.

## Open production blockers (not solved by this patch)

- Apple X.509/JWS verified trust chain, StoreKit account association, Apple
  Notifications V2, and real iOS/Sandbox validation.
- Google real provider credentials and account association; authenticated RTDN,
  voided purchase reconciliation, runtime IAP endpoints and UI, durable key
  provisioning/rotation/backup and an operational recovery scheduler or queue.
  Current recovery is one explicit server method using a supplied key; it does
  not start automatically on process boot. Existing transactions without token
  records require the original provider evidence for recovery.
- Real AdMob SSV registration/HTTPS/verified callbacks, enabled intent issuance,
  user-triggered native ad UI, physical consent and ad SDK behavior. Delayed
  callbacks and production reward metadata policies require validation.
- Financial account deletion/anonymization and legal retention/support policy;
  capacity redesign/monitoring; no safe TTL eviction is introduced.
- Production catalog, hosted deployment, device tests, app store publishing.
- Full security audit, secret history scanning, complete CI integration tests,
  and main/develop release process are still separate work.

References for provider semantics and cryptography:
- https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.productsv2
- https://developer.android.com/google/play/billing/lifecycle/one-time
- https://developer.android.com/google/play/billing/rtdn-reference
- https://pub.dev/documentation/pointycastle/4.0.0/
