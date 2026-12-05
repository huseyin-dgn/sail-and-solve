# GC-37 verification evidence

2026-12-05. [Technical report and eight-task matrix](../../GC37_SOCIAL_SYSTEM.md). Existing applied candidate and migration preserved after power interruption; successful unaffected tests were not repeated.

| Evidence | Actual result |
| --- | --- |
| `migration-up.log` | Migration 023 applied additively; existing database not reset. |
| `social-server-initial.log` | Social API unit 1 PASS; first integration attempt failed because local Docker/Auth was unavailable. Not treated as application acceptance. |
| `social-integration-initial.log` | Initial 3/3 real Auth/API/PostgreSQL social integration PASS, including genuine ranked replay. |
| `social-integration-boundaries.log` | Expanded run: 6 PASS; held closure had incorrect expected 200 vs actual valid 202. |
| `social-closure-final.log` | Corrected exact 202/held assertion and financial/privacy state checks: 1/1 PASS. Combined unique social integration total 7, not 10/11. |
| `backend-regression.log` | 15/15 real Auth/cloud/ranked regressions PASS. |
| `closure-regression.log` | 3/3 existing held/approved/lost-ACK/existing-right settlement regressions PASS. |
| `social-controller-initial.log` | 3/3 controller tests PASS. |
| `social-widget-final-pass.log` | 3/3 final TR/EN interaction/clipboard/owner-session widget tests PASS. Earlier widget logs are incomplete diagnostics, not passes. |
| `mobile-regression.log` | 17/17 account/cloud/ranked/navigation cases PASS, concurrency 2. |
| `sql-summary.log`, `sql/` | 73 actual pgTAP assertions PASS, including 12 social. Plans, failures, exits and skip/TODO checked by strict runner. |
| `analysis-final.log`, `format.log` | Final analyzer and scoped formatting evidence. |

Unique Dart total: **26 backend + 23 mobile = 49 PASS**. SQL 73 is separate. No historical GC-34/GC-33 total is added. Successful tests survived the power interruption; only unfinished checks resume. Backend integration concurrency 1, mobile at most 2, heavy builds sequential. No provider success is simulated as production verification.

Baseline files: `head-before.txt`, `branch-before.txt`, `status-before.txt`, `index-before.patch`, `patch-before.diff` and `art-before.json`. The initial working tree intentionally contained the supplied patch; it is not claimed clean. HEAD is `92cefb16fe20b91470734979dc91f42c9e61681b`, branch develop. Final integrity verifies unchanged HEAD/index, all original 22 migrations, 206 art assets and the 45 HD subset.

Build/Chrome/restart/restore results and remaining checks are completed in the final delivery entry below. No hosted CI or physical-device PASS is implied. Existing GC-34 recovery caveats and production/legal/capacity gates apply.

## Final delivery

Eight local subtasks: **8 PASS / 0 PARTIAL / 0 FAIL / 0 BLOCKED**. Physical-device, production-load and hosted-CI readiness are outside this local acceptance and remain NOT_TESTED.

| Evidence | Final result |
| --- | --- |
| `analysis-final.log`, `format-final.log` | No issues; 12 scoped Dart files, zero format changes. Compatibility annotations follow existing Material screens; no framework rewrite. |
| `android-debug-build.log`, `web-release-build.log`, `docker-build.log` | All three required builds PASS. Debug APK is not production signing acceptance. |
| `docker-runtime.json` | Non-root, readonly, fixture rejection, own volumes and 11 table digests preserved across new-image startup/restart. |
| `chrome-flow-complete.log` | Actual A/B social send/accept/verified-score/pending/block/privacy assertions completed; later switch-login timeout retained honestly. |
| `chrome-switch.log`, `chrome-result.json` | Remaining account-switch phase PASS. Combined phase evidence, not one pristine full browser invocation. |
| `social-restart.json` | Actual restart of a non-empty accepted graph; all 11 financial/cloud/social table count/digests unchanged. |
| `restore-proof.json` | Isolated migration-023 restore PASS; 11 matching tables, two profiles retained, stale sessions revoked/social denied, exact provider retry no second grant. Live database not restored/reset. |
| `social-capacity.json` | Actual database/relation/index sizes. Finite quotas and 350 MB admission gate retained; not a load benchmark. Rolled-back global-boundary fixture writes can leave allocated dead space. |
| `apk-secret-scan.json`, `web-secret-scan.json`, `image-secret-scan.json`, `known-secret-artifacts.json` | No secret findings in their covered patterns/known server credential bytes; runtime image excludes tool/test files. |
| `integrity-final.json`, `test-counts.json`, `secret-current.json` | Final HEAD/index/original migrations/art/whitespace, unique test counts and scoped current-tree secret check. |

Backup contains sensitive Auth/social/financial data and remains encrypted under ignored `.local` with owner-only ACL. The prior encrypted backup was preserved. Two unused managed GraphQL function ACL entries are excluded from the application-scoped isolated restore, as documented in GC-34; portable machine-loss/key-ring recovery is NOT_TESTED. Real restore must reconcile erasure/block changes after backup before releasing quarantine. Only this project's named containers were explicitly operated on; no DB reset or financial-record purge.

No successful automated suite/build was repeated on resume. Browser continuations resolved only incomplete phases. No commit/push/stash/reset/clean, deployment, paid/provider operation, new gameplay/design/performance work or GC-38.
