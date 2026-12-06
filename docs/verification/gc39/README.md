# GC-39 verification evidence

Date: 2026-12-05. Base/retained HEAD `70c2b8380ce5079090a76f2880c7e8260cbddb52`, `develop`. [Technical report and task matrix](../../GC39_REMOTE_CONFIG.md). Evidence covers the existing isolated local stack; no hosted provider/deployment or physical-platform claim.

## Test accounting

`test-counts.json`: **112 unique Dart PASS** = **5 shared + 33 backend + 74 mobile**, comprising **26 new + 86 affected regressions**. **111 SQL assertions** are separate. Setup/teardown, overlapping reruns, failed attempts and historical totals are excluded.

| Scope | Contributing evidence |
| --- | --- |
| Strict shared config (2) | `contracts-initial.log` |
| Generated remote pack/certificate/bounds (3) | `pack-initial.log`, `pack-chrome.log`; actual Chrome replay, same cases counted once |
| New backend unit/integration (10) | `server-initial.log`, first two passing cases of `server-boundaries.log`, `server-boundaries-final.log`, `maintenance-final.log`, `replay-auth-race-final.log` |
| Mobile controller (5) | `mobile-initial.log`, `mobile-policy-boundaries.log` |
| Verified cache, transport, offline Core/save/reward (4) | `repository-final.log` |
| TR/EN maintenance/cached Journey widgets (2) | English pass in `screens-final.log`, Turkish pass in `screens-tr-final.log` |
| Existing ranked/social/push backend (18) | `backend-regression.log` |
| Financial capacity/ACK retry (2), closure (3) | Capacity pass in `economy-regression.log`, `economy-ack-final.log`, `closure-regression.log` |
| Existing affected app/daily/account/Journey/Endless/ranked/store (63) | `mobile-regression.log` |
| SQL role/privacy/economy/social/push/config contracts (111) | `sql-summary.log`, `sql/*.log`; all plans/counts validated, no skipped assertions |

Failure logs are deliberately retained. Resolved causes: Windows SQL command-line length (fixture stdin transport); invalid ad/canonical receipt test setup; already-finalized mock HTTP request; accumulated expired capacity fixtures; missing test import/localized selector; browser CSP string-eval and viewport selectors; browser refresh cooldown and rendered transfer timing. Successful unaffected cases were not rerun to erase failures.

## Runtime, builds and integrity

| Evidence | Result |
| --- | --- |
| `pub-get.log`, `migration-up.log` | Workspace resolution; additive 025/026 on existing DB; no reset or lockfile upgrade. |
| `analyze-clean.log`, `format-check.log` | Clean analysis; 33 scoped Dart files, zero formatting changes. Earlier lint logs retained. |
| `android-debug-build.log`, `web-release-build.log`, `docker-build.log` | Android debug, Web release, Docker AOT PASS, sequential heavy builds. Web Wasm message is a successful dry run, not a tested Wasm product. |
| `pack-cli.log`, `chrome-admin-final.log`, `chrome-admin.json` | Real CLI certificate pack; Chrome Auth, all four roles, outsider denial, CAS conflict, publish/rollback, actual upload and bounded readonly auditor; no token persistence. |
| `docker-runtime.log`, `docker-runtime.json` | Actual restart with nonempty config revisions/admin/draft/pack/push; 16 table digests and own volumes unchanged; default admin 404, fixture guard, non-root/readonly and bounded local logs. |
| `capacity-fixture-maintenance.json` | Bounded canonical expiry/archive; 1,062 intent rows retained and five financial table digests unchanged. |
| `apk-secret-scan.json`, `web-secret-scan.json`, `image-secret-scan.json`, `known-secret-artifacts.json` | Zero pattern/known-local-server-key findings; image excludes test/tool/env files. |
| `integrity-final.json`, `diff-check.log`, `status-final.txt` | HEAD/index retained, 206 art / 45 HD SHA-256 match; first 24 migrations/lockfile unchanged under checkout line-ending normalization; whitespace check clean. |

The mobile browser and isolated restore continuations were completed on 2026-12-06; see final evidence below. Private Auth fixtures, tokens, raw financial details, image tar and encrypted backup stay in ignored `.local`; no screenshots or credentials are published.

Backend integration concurrency 1, mobile at most 2. Other projects' Docker resources untouched. No commit/push/reset/stash/clean/deployment or subsequent-stage work. See the technical report for untested physical/iOS/hosted platforms, independent recovery, legal retention, capacity and provider gates.

## Final local acceptance (2026-12-06)

**8 PASS / 0 PARTIAL / 0 FAIL / 0 BLOCKED (local scope only).** Existing 112 unique Dart PASS and 111 SQL assertions remain unchanged; browser and restore continuations are not additional Dart or SQL test counts.

- `chrome-mobile-settled.log`: actual remote win and durable progress/reward; the script reached the bundled Journey step only after reload, offline replay and duplicate-reward assertions. Its bundled-stage automation error and lack of a single complete browser invocation are retained.
- `chrome-bundled-final.json`: separate fresh-browser continuation, genuine `journey-development/dense-simple` win via normal manual UI after automation timeout; saved attempt survived reload, zero JS page errors in this continuation, no injected save writes. Full automation is not claimed.
- `restore-proof-initial.json`: first isolated restore matched 16 tables but had no nonempty draft. `restore-proof-followup.json`: nonempty draft cleared, 16 matching table digests, restored roles/sessions/push registrations cleared, stale access denied, published config/packs and financial dedup preserved. Original DB not restored or reset.
- `config-cleanup-final.json`: temporary maintenance policy rolled back and known test draft cleared by a new identical published revision; history preserved.

Prior build/analysis/artifact/integrity evidence remains scoped to the unchanged runtime implementation; follow-up uses the existing build. All production/physical/hosted/portable-recovery/legal/provider gates above remain open. No claim of all-browser automation PASS, production readiness, or independent machine-loss recovery.
