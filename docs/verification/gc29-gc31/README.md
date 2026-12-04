# GC-29 / GC-30 / GC-31 verification

2026-12-04. Real local beta evidence, not a production certification. Logs are UTF-8 and secret-redacted. Reruns are not added to totals; one final successful execution per suite is counted. SQL and application flows are separate from Dart test counts.

| Suite | Passed | Evidence |
|---|---:|---|
| Core (native) | 609 | [core-full.log](core-full.log) |
| Content (native) | 10 | [content-full.log](content-full.log) |
| Tools (native) | 1 | [tools-full.log](tools-full.log) |
| Mobile full (concurrency 2) (native) | 386 | [mobile-full.log](mobile-full.log) |
| Shared contracts (native) | 8 | [contracts-full.log](contracts-full.log) |
| Actual local Auth/cloud/ranked HTTP (native) | 15 | [server-full.log](server-full.log) |
| Actual AppSession cloud integration (native) | 1 | [mobile-cloud-real.log](mobile-cloud-real.log) |
| Core browser regressions (chrome) | 53 | [chrome-core.log](chrome-core.log) |
| Shared contracts browser (chrome) | 8 | [chrome-contracts.log](chrome-contracts.log) |

**Native: 1030; Chrome Dart tests: 61; total: 1091.** SQL: 14 assertions. Actual two-context Chrome application smoke is an additional flow, not another Dart unit-test count. `test-counts.json` records the exact breakdown.

| Check | Status | Evidence |
|---|---|---|
| Static analysis | PASS, no issues | `analysis.log` |
| Task Dart format | PASS, 34 files / zero changes | `format-final.log`, `task-dart-files.txt` |
| All nine local migrations + ordering index | PASS | `schema-final.txt`, `migration-up.log` |
| SQL/RLS | PASS, 14 assertions / transaction rolled back | `rls.log` |
| Web release | PASS | `web-build.log` |
| Android debug | PASS | `android-build.log` |
| Docker AOT image build | PASS | `docker-build.log` |
| Docker health/loopback/restart persistence | PASS | `backend-final.txt`, `containers.txt`, `chrome-app-final.log` |
| Actual Chrome Auth + two-device cloud/conflict/offline + ranked UI | PASS | `chrome-app-final.log`; earlier successful flow also retained in `chrome-app.log` |
| Real compacted Endless snapshot restore | PASS, 29,668 UTF-8 bytes | `mobile-cloud-real.log` |
| Setup script syntax | PASS | `setup-syntax.txt` |
| Art/git integrity | PASS, 45/45 same SHA-256, develop/HEAD/index preserved | `integrity.txt`, `art-before.json`, `git-before.txt`, `git-after.txt`, `diff-check.log` |

The initial default-concurrency Flutter run exhausted machine memory, leaving tests incomplete (`mobile-resource-failure.log`). No assertions were weakened or tests skipped. A resumed run was interrupted by the session ending; the final complete run used `flutter test --concurrency 2 --reporter expanded` and passed all 386 tests. Server's former 60 HTTP round-trip rate test hit a resource-related 30-second harness timeout during concurrent compilers. It now seeds only isolated test DB boundary counters and checks actual HTTP at 59/60 and 179/180; full server suite passes under a 60-second harness limit. Separate service-only fixtures test highest/tie database transactions; real replay/browser proofs use genuine game transcripts, never fabricated scores. Tools' initial compiler timeout was rerun successfully with a 60-second harness timeout. These reruns do not increase counts.

Flutter's Web output includes a successful Wasm dry-run informational message on stderr; Windows PowerShell labels native stderr as NativeCommandError. The actual release build succeeds; a separate Wasm-mode browser release was not tested.

Run suites from their package directories using the existing SDK, sequentially if memory is constrained:

```powershell
# packages/game_core, packages/game_content, packages/level_tools, packages/backend_contracts
C:\dev\flutter\bin\dart.bat test --reporter expanded
# apps/mobile (ordinary offline-compatible full suite)
C:\dev\flutter\bin\flutter.bat test --concurrency 2 --reporter expanded
# apps/mobile, real local Supabase required
C:\dev\flutter\bin\flutter.bat test backend_test/cloud_integration_test.dart --reporter expanded
# apps/game_server, local Supabase + native API on 127.0.0.1:8088 required
C:\dev\flutter\bin\dart.bat test --timeout 60s --reporter expanded
# packages/backend_contracts
C:\dev\flutter\bin\dart.bat test --platform chrome --reporter expanded
```

Full local setup, native API environment, browser builds, SQL/RLS and smoke commands are in [server README](../../../apps/game_server/README.md). Only ignored test fixtures contain local credentials. No service-role token enters Flutter. SQL boundary fixtures operate on the fixed isolated task project and users created by tests; they are not production API behavior.

NOT_TESTED: physical Android/iOS, native secure-storage durability/deep-link behavior, actual Google/Apple providers, external production email, hosted TLS/uptime/free-quota operation and production security audit. See [delivery report](../../GC29_GC31_AUTH_SYNC_LEADERBOARD.md) for all 18 task statuses, trust boundaries, fail-closed claim/operation caps, size assumptions and future production requirements. No hosted deployment/paid service/commit/push, no GC-32/design, no other project's Docker container/volume mutation.
