# GC-38 verification

2026-12-05. [Technical report and eight-task matrix](../../GC38_NOTIFICATIONS.md). The initial tree already contained the supplied patch and lockfile additions; it was not reapplied. Baseline HEAD `9657690a79cc75d71a3ead24faf81430c475c87e`, develop, empty index preserved.

| Evidence | Actual result |
| --- | --- |
| `pub-get.log`, `sdk-compatibility.json`, `pub-advisories.json` | Workspace resolution; installed SDK API/minimum checks; 154 Pub packages, zero OSV advisories. No unrelated upgrade. |
| `migration-up.log` | Migration 024 applied additively to existing isolated PostgreSQL; no reset. |
| `push-unit-initial.log` | 3/3 encryption/strict API/FCM v1 unit cases PASS. |
| `push-dispatch-mock.log` | 1/1 additional dispatcher case PASS with accepted/unregistered/timeout/pre-send rejection outcomes; no real provider calls. |
| `push-integration-initial.log` | 2/2 actual Auth/API/PostgreSQL cases PASS. |
| `push-boundaries.log` | 3/3 additional concurrent registration/session-token/owner-global quota/cleanup/quiet-expiry/accept-block-held-closure cases PASS. Global quota fixtures roll back. |
| `mobile-notification-initial.log` | Original 3 preference + 1 coordinator cases PASS. |
| `coordinator-final.log` | Final 6/6 coordinator cases PASS, including reset OFF server reconciliation, genuine rewards, revocation and stale token/ACK/account switch. The original coordinator case is counted once. |
| `notification-widget-final.log` | 2/2 TR/EN unsupported/disabled/no-permission-token widget cases PASS. Earlier failure was a test scrolling to an unbuilt lazy-list child; assertions were retained and only scrolling fixed. |
| `mobile-regression.log` | 17 unaffected account/app/settings/daily mission/reward/navigation cases PASS; two new widget failures were resolved by the focused log above. No claim of one pristine full invocation. |
| `backend-regression.log`, `closure-regression.log` | 13 social/Auth + 3 existing financial closure cases PASS. |
| `sql-summary.log`, `sql/` | 89 pgTAP assertions PASS: 16 new push and 73 affected prior security/social assertions; plan/count/exit/failure/skip checks enforced. |
| `analysis-verified.log`, format logs | Scoped Dart format and fatal-info analysis. Early analyzer diagnostics retained; required SDK compatibility annotations/import ordering corrected. |

Overlapping runs and historical GC-34/GC-37 totals are not added. Backend integration concurrency 1; mobile concurrency at most 2. No Core/Content/LevelTools historical suite. No tests deleted/skipped or assertions weakened. New legacy outer-preference test, build, Chrome, restart/restore, artifact and final integrity evidence is recorded in the completed delivery entry below.

Baseline files (`head-before`, `branch-before`, `status-before`, `index-before.patch`, `patch-before.diff`, `art-before.json`) remain original. Final checks must preserve all first 23 migrations, existing 206 art assets / 45 HD and HEAD/index. The new native `ic_notification.xml` is an intentional vector addition, not a changed game-art asset.

## Final delivery

Matrix: **6 PASS / 2 PARTIAL / 0 FAIL / 0 BLOCKED**; details in the main report. Native OS permission/scheduling and real platform/provider delivery remain PARTIAL; no physical-device, iOS build, hosted CI or scheduler PASS is claimed.

Unique current total **54 Dart PASS** = **25 backend + 29 mobile**; **89 SQL assertions** separate. `preferences-migration-final.log` adds the one actual outer-AppPreferences legacy/migration case. `test-counts.json` reconciles overlapping logs; earlier-stage historical totals are excluded.

| Evidence | Final result |
| --- | --- |
| `dependency-delta.json` | 16 packages added; no existing locked version changed or unrelated upgrade. |
| `analysis-last.log`, `format-check.log` | No issues; 20 scoped Dart files, zero format changes. |
| `android-debug-build.log`, `web-release-build.log`, `docker-build.log` | All required builds PASS. Debug build installed API 37 using existing accepted SDK license; no Firebase app configuration files. |
| `docker-runtime.json` | Non-empty push registration and 12 table digests/own volumes survive actual restart. Non-root/readonly, bounded local logs, loopback ports and production fixture rejection PASS. |
| `chrome-accessibility-flow.log`, `chrome-result.json` | Actual Chrome rendered accessibility settings/reload PASS; unsupported Web, enable disabled, zero permission/query/subscription/FCM-installation calls and JS errors. Prior canvas pointer/scroll failures retained; no pointer-hit-test PASS implied. |
| `restore-proof.json` | Migration-024 isolated restore PASS; 12 matching tables, two social profiles, sessions revoked, push rows zero, stale registration denied, no duplicate financial grant. Live DB untouched by restore. |
| `apk-secret-scan.json`, `web-secret-scan.json`, `image-secret-scan.json`, `known-secret-artifacts.json` | Zero findings within pattern/known-local-server-key coverage. API image excludes test/tool/config files; no live `--send` or real provider call. |
| `integrity-final.json`, `test-counts.json`, `secret-current.json` | Original HEAD/index/23 migrations/art hashes, intentional vector, whitespace, unique counts and current-tree redacted secret check. |

Backup stays encrypted in ignored owner-ACL `.local`; prior backup preserved. Two unused managed GraphQL ACL entries are excluded in the existing application-scoped restore; Auth/application privileges remain. Independent portable key recovery/native backup/keychain transfer and all prior GC-33/34 release gates remain open. Successful unaffected tests were not repeated; additional runs target new behavior or resolve recorded failures. Heavy builds were sequential; mobile concurrency 2, backend integration 1. No commit/push/reset/stash/clean/deployment or GC-39 work.
