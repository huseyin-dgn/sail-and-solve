# GC-33-FIX evidence — 2026-12-05

Baseline: develop / eae661da8dd7c4099d4b9720a64f97f5f0d5efaa, with the user's already applied 19-file patch. No git apply or prevalidated analyze/four-test result is counted as a fresh result. The patch was preserved and extended, not reapplied or rewritten.

| Current-run suite | PASS | Evidence |
|---|---:|---|
| Complete affected backend, concurrency 1 | 38 | server-full.log |
| Complete mobile, concurrency 2 | 402 | mobile-full.log |
| Real local store/cloud integration, concurrency 1 | 2 | mobile-backend-real.log |
| Encrypted journal / narrow notification lookup SQL | 12 | play-token-rls.log |
| Existing economy RLS regression SQL | 12 | economy-rls.log |

**442 Dart tests + 24 SQL assertions** this run, excluding duplicate targeted runs. Successful subsets: crypto-lifecycle.log (5 before extension), patch-db.log (13), new-server.log (10), mobile-targeted.log (16). These are included in final suites and are not added again. runtime-api.log retains the initial normalized-query failure; the raw-query contract was corrected, and the final 38-test backend run passes the strengthened assertions. Failed/intermediate attempts are not successful test counts. Previous 1110 Dart / 26 SQL / 399 mobile results remain historical. No unrelated Core/Content/Level Tools/shared-contract suite was rerun: their sources and transitive game rules did not change.

| Final check | Status | Evidence |
|---|---|---|
| Additive migrations 015 / 016, no DB reset | PASS | backend-start.log, migration-up.log, schema-final.txt |
| Static analysis --fatal-infos | PASS | analysis.log |
| Scoped formatting | PASS | format-check.log, format-final.log, task-dart-files.txt |
| Android debug | PASS | android-build.log |
| Web release | PASS | web-build.log |
| Docker AOT | PASS | docker-build.log |
| Production fixture startup/router rejection | PASS | release-guard.log; server-full.log |
| Actual container restart preserves financial state | PASS | persistence-before.txt, persistence-after.txt, backend-final.txt |
| HD/all art SHA-256; HEAD/index; whitespace; secret check | PASS | integrity.json, art-before.json, art-after.json, git-before.txt, git-after.txt, diff-check.log |

## Commands and trust boundaries

The existing local startup helper applied 015 additively; `supabase@2.75.0 migration up --local` applied 016. Neither operation reset the DB or used a hosted project. SQL pgTAP ran in transactions with rollback, with plan/`not ok` inspection as well as exit status. The old financial fixtures were retained; receipt/provider identity immutability was never disabled to clean users or free capacity.

From apps/game_server: `dart test --concurrency 1 --timeout 60s --reporter expanded`. The temporary native API at 127.0.0.1:8088 used the ignored existing local credentials during integration, then was stopped. The verified AOT API remains on 127.0.0.1:8089; restart the native entrypoint with that ignored server configuration before reproducing the native integration commands. Local tests bind additional ephemeral loopback HTTP servers and use real Supabase Auth/HTTP/Postgres. Provider tests use generated signatures or a provider HTTP fixture/mock transport; they are **not actual Google/Apple provider success**. The reconstructed fulfillment/key ring uses durable DB ciphertext, not a memory token cache. API status never returns token/ciphertext. User JWT is not provider callback authentication; signature/OIDC proof is required in the isolated provider fixture. The ordinary runtime rejects that fixture and has disabled providers.

From apps/mobile: `flutter test --concurrency 2 --reporter expanded`; then `flutter test backend_test --concurrency 1 --reporter expanded`. Store/cloud integration uses actual Core hints, Auth, ledger and cloud restoration to verify that personal snapshots cannot recreate server money or consumed entitlements. Native controller/SDK lifecycle tests use explicit fakes and are not physical payment/ad tests. No test was deleted, skipped or weakened.

Formatting: `dart format` only the listed 21 task Dart files, followed by `dart analyze --fatal-infos`. Builds, sequentially: `flutter build apk --debug --no-pub`; `flutter build web --release --no-pub --dart-define-from-file=../../.local/mobile-defines.json`; `docker build -f apps/game_server/Dockerfile -t sail-solve-game-server:gc33-fix .`. The fixture startup guard runs the resulting image with `--rm --network none -e MONETIZATION_FIXTURES=true` and expects a nonzero exit. The production entrypoint has no fixture enable switch. Actual local API restart is separate from reconstructed in-process fulfillment tests.

CI's added no-Supabase server unit command includes cipher/lifecycle/OIDC tests at concurrency 1; mobile concurrency is 2. Its paths/commands were checked and run locally; no GitHub Actions workflow was triggered or hosted CI PASS claimed. SQL/API integration is intentionally not claimed to run in the current CI job. No SDK/dependency versions were upgraded; server JWT verification uses an already locked workspace dependency.

SSV raw-byte limitation was discovered using a local raw HTTP experiment: dart:io normalizes query escapes. The shared callback now fails closed without the original `X-Ssv-Raw-Query` ingress value; a header alone is never evidence. The signature validates the raw bytes and the header must canonically match the request. No real ingress/Google callback has been configured or deployed. See the [completion report](../../GC33_FIX_COMPLETION.md) for the exact contract and remaining production software work.

## Untested/blocked

Real AdMob/UMP/native lifecycle, Play catalog/obfuscated account/license test/PubSub delivery and real provider credentials: NOT_TESTED/BLOCKED. No live ad, purchase, consume or refund request. Apple software verifier is BLOCKED independently of absent Apple account/macOS/iOS/Sandbox. iOS builds/physical device behavior/hosted deployment: NOT_TESTED. No commercial policy, legal retention, capacity redesign, broad security audit or GC-34+ work.

The existing isolated sail-solve-gc29 project/network/DB/Auth volumes and loopback ports remain. Only its API container is replaced/restarted for final proof. No other Docker project/container/volume is changed. Git HEAD/index and all existing art are compared to this run's baseline. No commit/push/stash/reset/clean.
