# GC-32 / GC-33 verification

2026-12-04. Local development evidence; real provider success is not claimed. Reruns are counted once per suite. SQL assertions and actual application scenarios are separate from Dart tests.

| Suite | Platform | Passed | Evidence |
|---|---|---:|---|
| Core regression | Native | 609 | core-full.log |
| Shared contracts | Native | 10 | contracts-full.log |
| Auth/cloud/ranked/store/provider server | Native | 27 | server-full.log |
| Full mobile, concurrency 2 | Native | 399 | mobile-full.log |
| Real AppSession/cloud/store integration | Native | 2 | mobile-backend-real.log |
| Core economy/help/reward/daily/solver/generation/compaction | Chrome | 53 | chrome-core.log |
| Shared contracts | Chrome | 10 | chrome-contracts.log |

Totals: **1047 native + 63 Chrome = 1110 Dart test executions**. SQL: **26 assertions** (14 existing + 12 economy). Final task/owner/cloud focused checks are in mobile-store-final.log (25, included in the mobile total, not added again). Final JSON counts are in test-counts.json.

| Check | Status | Evidence |
|---|---|---|
| Static analysis | PASS, no issues | analysis.log |
| Scoped formatting | PASS | format-final.log, task-dart-files.txt |
| Additive migrations 010-014 | PASS, no reset | migration-up.log, schema-final.txt |
| Default-deny RLS / grants / immutable receipt/catalog | PASS, 26 assertions; rollback | economy-rls.log, rls-regression.log |
| Android debug with actual Ads/Billing SDK | PASS (build only) | android-build.log |
| Web release / native unavailable | PASS (build; runtime below) | web-build.log |
| Docker AOT image | PASS | docker-build.log |
| AOT fixture-startup guard | PASS, expected exit 255 with no network | release-guard.log |
| Local API health/security limits | PASS | backend-final.txt, containers.txt |
| Real Chrome earned-credit and server-ledger store | PASS, real earned credits / Core / API / DB | chrome-store.log |
| Actual Docker restart preserves financial state | PASS, state retained after restart/reload | chrome-store.log |
| Initial/final Git/index and 45 HD hashes | PASS | git-before.txt, git-after.txt, integrity.txt, art-before.json, diff-check.log |

## Provider/platform readiness

| Capability | Local fixture | Actual DB/API | Build | Real provider/device |
|---|---|---|---|---|
| Personal hint store | Real Core, not fake reward | Personal durable save | Android/Web | Actual Chrome earned Journey credits; physical NOT_TESTED |
| Server coin/right store | Explicit trusted service-only seed | PASS, real Auth/HTTP/Postgres/unique consumption | Docker/Android/Web | Production paid funding disabled |
| Rewarded SSV | PASS, generated local ECDSA chain and real HTTP callback | PASS, one-time test grant | SDK Android/Web guard | Google SSV delivery BLOCKED: no public HTTPS/provider setup |
| Play consumable | PASS, actual adapter against local HTTP provider fixture | PASS, grant-before-consume/ack retry/refund | Native SDK Android build | License/sandbox/console credentials BLOCKED |
| Apple | Unavailable verifier rejects input; no positive JWS verification | No Apple grant path | Dart/SDK dependency only | BLOCKED: vetted verifier, credentials and macOS/iOS |
| Consent/reward playback | Lifecycle/guard fixtures only | No runtime reward callback route | SDK Android build | NOT_TESTED; no real/test ad played |
| Physical Android | Not a simulated device success | N/A | APK available | NOT_TESTED: adb device list empty |
| iOS/StoreKit | No runtime success claim | N/A | iOS build NOT_TESTED | BLOCKED on Windows/no Apple sandbox |
| Hosted production | No local fixture can establish it | Local only | Stateless candidate image | NOT_DEPLOYED; monetization readiness blocked |

## Evidence boundaries

Server tests use real local GoTrue confirmation/Mailpit, PostgreSQL/RLS and HTTP. Server grants used to fund store fixtures are explicit isolated test sources, never client balance injection or verified Google purchase claims. The SSV fixture uses its own generated private key only in server test code; production trust source is fixed Google HTTPS. Play requests from the real adapter are forwarded by a test transport to an actual local HTTP fixture; this tests state/request/fulfillment behavior, not Google credentials. Apple verification stays unavailable.

The mobile store/cloud integration earns actual Journey 95 XP/90 personal credits, uploads a real baseline, applies a server-funded real Core hint and restores an earlier cloud copy. Server balance stays 20 and the entitlement stays consumed. Existing integration also restores actual daily/receipts and a compacted Endless journal without duplicate personal reward.

Chrome uses real UI commands and read-only saved-state inspection. Personal store funding is earned by genuine Journey gameplay. Server store funding is the explicitly labeled 25-credit trusted development fixture; purchase/consumption/status then use actual API/Postgres. No fake score, wallet injection, live ad, payment or screenshot is used. The final scenario includes account login, explicit profile binding/cloud baseline and Docker API restart/reload.

Tests retained exact financial fixtures intentionally: immutable receipts/provider identities were not disabled/evicted to clean test users. Existing local DB was not reset. Financial self-deletion is safely blocked for retention review; nonfinancial deletion regression remains successful. This retention/support restriction is a production blocker, not a legal retention policy.

The first Chrome attempt proved the actual personal hint, then required normal focus/keyboard/frame handling in the login automation. The stale unavailable-auth notice was corrected. Final scope also fences confirm dialogs, SDK identity mismatch and pending hints across account changes/reset. Final successful logs, rather than intermediate attempts, determine counts. Content/level_tools were unchanged with no affected transitive content/generation behavior, so their historical suites were not rerun.

## Local reproduction

Use the existing SDK and run compilers/builds sequentially. Mobile must keep concurrency 2 (or 1 under memory pressure).

```powershell
# Root; only the existing task's local containers/volumes are used.
tools/start_local_backend.ps1 -PrepareBrowser -BuildApi
# apps/game_server: explicit isolated development funding for the UI only
C:\dev\flutter\bin\dart.bat run tool/prepare_commerce_ui.dart
# apps/game_server, native API 127.0.0.1:8088 using ignored local server env
C:\dev\flutter\bin\dart.bat test --concurrency 1 --timeout 60s --reporter expanded
# apps/mobile
C:\dev\flutter\bin\flutter.bat test --concurrency 2 --reporter expanded
C:\dev\flutter\bin\flutter.bat test backend_test --concurrency 1 --reporter expanded
C:\dev\flutter\bin\flutter.bat build apk --debug
C:\dev\flutter\bin\flutter.bat build web --release --dart-define-from-file=../../.local/mobile-defines.json
# Root, serve release separately on loopback before the smoke
python -m http.server 8767 --bind 127.0.0.1 --directory apps/mobile/build/web
python tools/store_chrome_smoke.py
```

Core/contracts native and contracts Chrome tests run from their package directories with `dart test` / `dart test --platform chrome`. Chrome Core's exact selected test list appears in chrome-core.log. SQL commands use `Get-Content supabase/tests/economy_rls.sql -Raw | docker exec -i supabase_db_sail-solve-gc29 psql -U postgres -d postgres -v ON_ERROR_STOP=1` and the existing rls.sql. Full server configuration/setup is in [server README](../../../apps/game_server/README.md).

No commit/push/stash/reset/clean, hosted deployment, paid service, real payment/ad, unrelated Docker project changes or GC-34+ work. See [technical report](../../GC32_GC33_STORE_MONETIZATION.md) for all 20 statuses, security/retention/resource limits and remaining production blockers.
