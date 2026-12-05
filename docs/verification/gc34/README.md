# GC-34 verification index

2026-12-05, local Windows/Docker/Chrome. Acceptance and limitations: [technical report](../../GC34_SECURITY_DATA_PROTECTION.md). No hosted execution or production provider verification is implied.

## Commands and unique test accounting

All package commands use the existing `C:\dev\flutter` SDK with locked dependencies. Heavy processes run sequentially; Flutter tests use `--concurrency 2`, backend integration tests use `--concurrency 1`. Existing Core/Content/LevelTools/contracts were unchanged and their historical successful totals are excluded.

| Evidence | Result / interpretation |
| --- | --- |
| `server-full.log` | Initial full backend: 49 PASS, one fresh-proof test failed because a synthetic modified JWT was correctly rejected by GoTrue. Kept for audit. |
| `server-closure-final.log`, `security-final.log` | Real AMR/refresh fixture replaces the invalid synthetic test; closure, lost Auth-delete acknowledgement and unpaid expiry pass. |
| `backend-final.log` | Final affected API/economy/provider/security/ranked files, 35/35 PASS. Retain unaffected Auth/cloud/crypto/OIDC passes from the full run. |
| `http-concurrency.log` | 2/2 aggregate-read/actual eight slow HTTP body tests PASS. The added HTTP test found and verified the flush-before-cancel 408 correction. |
| `mobile-full.log` | Full mobile: 408 PASS, one newly added terminal-store test ran against the previous compiled controller. Failure log retained. |
| `mobile-store-final.log` | Fresh final controller/store file: 8/8 PASS, including terminal pending cleanup. Resolves the full-run failure. |
| `mobile-backend-real.log` | 2/2 actual Auth/API/PostgreSQL store/cloud integration PASS. |
| `tool-tests-final.log` | 4/4 Python tests PASS: public key distinction/redaction, UTF-16/private material, key-ring detection and strict pgTAP plan/failure/skip/exit validation. |
| `sql-summary.txt`, six `*_rls.log` / `security.log` | 61 actual pgTAP assertions PASS; all plans/counts checked, zero skip/TODO. Old assertion files retained unchanged. |
| `analysis-final.log`, `format-final.log` | `dart analyze --fatal-infos`: no issues. Task-scoped format check: 23 files, zero changes. |

Unique current Dart total: **53 backend + 409 mobile + 2 real integration = 464**. These are successful unique test cases assembled from preserved full runs and final affected reruns, not the sum of overlapping logs and not a claim of one flawless full invocation. Python and SQL totals are separate. Previous GC-33-FIX's 442 tests and older 1110/1030 totals are historical, not additional current tests.

Examples of actual commands:

```powershell
# From apps/game_server
C:\dev\flutter\bin\dart.bat test --concurrency 1
C:\dev\flutter\bin\dart.bat test test/local_economy_test.dart test/provider_verification_test.dart test/monetization_api_test.dart test/security_integration_test.dart test/security_unit_test.dart test/local_ranked_test.dart --concurrency 1
# From apps/mobile
C:\dev\flutter\bin\flutter.bat test --concurrency 2
C:\dev\flutter\bin\flutter.bat test test/store_test.dart --concurrency 2
# From repository root
python tools/run_sql_checks.py --container supabase_db_sail-solve-gc29
python -m unittest discover -s tools -p test_security_checks.py
```

Exact file names in logs take precedence over illustrative commands; real integration tests use ignored local fixtures, never hosted/provider credentials. New SQL cases exercise live-session/default-deny grants, closure retention, safe expiry and held-account settlement. Backend cases cover A/B isolation, revoked/expired/anonymous sessions, schema/size/budget/deadline/concurrency, financial idempotency/reversal, archive/cloud compaction, closure recovery and reconciliation. Native storage/callback behavior is tested with injected storage; physical platform behavior is NOT_TESTED.

## Build, operations and scans

`android-debug-build.log`, `android-release-build.log`, `web-release-build.log`, `docker-build.log`, `docker-runtime.json`, `chrome-security.log`, `restore-proof-final.json`, `capacity-final.json` and final integrity/secret JSON files record the corresponding final checks. A build is not a store-upload acceptance or physical device test. Existing Android release configuration signs with the debug key and retains the example application ID.

All four local builds **PASS**. Actual Docker restart/digest persistence and real Chrome Auth/cloud/confirmed closure **PASS**; personal offline profiles are identical after reload, Auth/session/cloud/rank rows zero, JS errors zero, provider calls zero. Final restore **PASS** at migration 022 (808418-byte consistent dump); original DB not restored/reset. APK/Web/image pattern scans and exact known server credential checks **PASS**. Final capacity measurements and model are numeric in JSON and summarized in the main report.

Secret scanning: `security_checks.py --history` scans current tracked/unignored text and all selected historical blobs in a batched stream, printing only redacted locations/types. Large/binary skipped source files are counted explicitly; compiled APK/Web/image artifact checks are separate. `dependency-advisories.json` covers 138 locked Pub packages. `maven-advisories.json` records the original three Guava findings; `maven-advisories-final.json` covers 139 resolved Maven packages after the targeted 33.7.2-android constraint, zero findings. Dependency scans use the official OSV querybatch API and are a dated result, not a future no-vulnerability guarantee.

`archive-maintenance.json` records explicit bounded unpaid expiry/safe archive maintenance: original canonical intent count unchanged, account/ledger/right/provider/journal hashes unchanged. It does not delete financial history to fit limits. `financial-report.json` is a redacted aggregate of a bounded readonly consistency page; fixture-induced mismatches remain reviewable and are not auto-repaired. `runtime-hardening.json` and `docker-runtime.json` verify named volumes/financial digests across this project's own container replacement/restart, loopback ports and bounded logs. No unrelated containers/volumes are operated on.

`restore-proof.json` retains the earlier migration-019 proof; `restore-proof-final.json` is the final schema proof. Both use an encrypted ignored local dump and an isolated generated temporary database. The live database is never restored/reset. Exact digests, stale-session revocation, financial quarantine and duplicate-grant behavior are tested. Two unused managed GraphQL function ACL entries are excluded from this local application-scoped restore; application/Auth ownership and grants are retained. DPAPI backup is user/machine bound. Independent key-ring escrow/portable disaster recovery NOT_TESTED.

## Repository integrity and remaining gates

`head-before.txt`, `branch-before.txt`, `git-before.txt`, `index-before.patch`, `art-before.json` are original baseline evidence and remain byte-for-byte preserved. Final integrity evidence compares all 206 assets including the 45 HD subset, HEAD, index and original migrations, plus `git diff --check`. No commit, push, stash, reset or clean. Final source changes are confined to GC-34 security/data/operations and documentation.

Hosted GitHub Actions is **NOT_RUN**. Physical Android/iOS secure storage/backup/deep-links, native desktop builds, external TLS/proxy, real Google/Apple/SSV, production signing and independently recoverable backup/key custody are **NOT_TESTED** or disabled. Legal retention/privacy/store compliance requires operator review. Existing GC-33 Apple verifier blocker remains. GC-35 was not started.

Delivery closure: [unique test counts](test-counts.json), [final integrity](integrity-final.json), [final source/history scan](secret-history-final.json), [known credential artifact check](known-secret-artifacts.json), [final restore](restore-proof-final.json) and [capacity model](capacity-final.json) are the final evidence references. The recorded history scan covers 588 current text files / 956 historical blobs, zero findings, with 300 binary/large exclusions stated explicitly. Resumed delivery preserves all original logs, including resolved failures; no successful test/build was repeated. Matrix: **6 PASS / 8 PARTIAL / 0 FAIL / 0 BLOCKED**. See `delivery-final.json` for the final reconciliation and fresh asset/HEAD/index/whitespace check.
