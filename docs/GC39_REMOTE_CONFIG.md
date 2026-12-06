# GC-39 — Remote configuration, content and local administration

Verification date: 2026-12-05. Base/retained HEAD: `70c2b8380ce5079090a76f2880c7e8260cbddb52`, branch `develop`. Local acceptance only; production gates below remain open. [Evidence](verification/gc39/README.md), [candidate and operator contract](GC39_REMOTE_CONFIG_CANDIDATE.md).

## Acceptance matrix

| Task | Status | Actual evidence / limit |
| --- | --- | --- |
| GC-39.01 | PASS | Exact shared/SQL allowlist, bounded private revisions, bundled defaults, malformed/timeout/regressed response fallback. |
| GC-39.02 | PASS | Explicit native loopback panel; real Auth Chrome viewer/editor/publisher/auditor isolation, outsider rejection; default Docker admin routes 404. |
| GC-39.03 | PASS | Concurrent CAS yields one winner/one conflict; publish/rollback append immutable revisions; role/revision capacity fixtures roll back. |
| GC-39.04 | PASS | SQL gates new admissions; existing ranked replay, exact financial retry/settlement/consume/refund/recovery and social/push withdrawals/closure pass. Advisory minimum build only. |
| GC-39.05 | PASS | CLI-generated pack uploaded through real Chrome; independent Core certificate replay on VM/Chrome, immutable/idempotent publication, validation bounds and revoked-during-verification rejection. |
| GC-39.06 | PASS | Bounded public refresh; real Chrome announcement, maintenance/advisory and same-period stickiness; controller proves next UTC period change and existing earned reward preservation. |
| GC-39.07 | PASS | Repository/Core/save/offline/duplicate-reward and TR/EN widget tests; actual remote browser win/reload/offline replay and separate manual bundled Journey win/reload. Automation timeout retained. |
| GC-39.08 | PASS | Prior RLS, regressions, analysis, three builds, restart and artifact checks; isolated restore with nonempty draft and final policy cleanup verified. |

No FAIL/BLOCKED status is hidden by a historical successful result. The last two rows were finalized on 2026-12-06 using the follow-up evidence below.

## Delivered behavior

Additive migrations **025/026** were applied to the existing isolated PostgreSQL database, without reset. The first 24 migrations are unchanged. Public config contains only the eleven named non-secret policy/presentation fields; no amount, SKU, reward value, provider activation, arbitrary URL/runtime code or client score/owner authority is accepted. Revision 0 is bundled fallback, never a server publication. Server SQL remains authoritative when a client falls back or stays offline.

The normal server has no admin router. The optional native panel requires explicit `CONFIG_ADMIN_ENABLED=true` and `HOST=127.0.0.1`; host/origin/forwarded-header checks and CSP apply. Login uses local Auth and the publishable key. Password input clears, access tokens stay in page memory, and no service credentials enter the page. Confirmed active sessions and recent proof are checked for writes/audits; stale/revoked sessions, direct RPC access and held closure are tested. Viewer reads; editor stages; publisher stages/publishes/rolls back; auditor reads bounded financial/account views without mutations. Publication uses draft/revision CAS and appends history rather than rewriting it.

Config pauses new admissions only. Already issued ranked runs and financial identities/rights retain their original policy. Social accept/reject/cancel/remove/block/unblock/opt-out, push disable and account closure remain possible. Daily count changes affect only a new UTC period; injected custom policies stay fixed. Existing mission identities, earned claims and wallet/XP values are preserved.

Remote packs are data, not executable rules. The existing generator and Core independently verify certificates under byte/depth/node/recipe/work budgets. Packs have immutable UUID/namespaced campaign identities, bounded publication (16 packs, at most 3 levels each), exact UTF-8 digest and role/session recheck after isolate verification. There are at most 512 revisions and 32 administrators. Capacity is finite; tests do not raise production limits. Mobile caches the last verified pack separately from personal saves, retains other campaign progress, and uses existing Journey settlement/reward deduplication. Bundled Journey/Endless/ranked authority is retained. Config trust is HTTPS transport plus strict schema; pack hashes/certificates are not independent publisher signatures.

## Targeted changes and validation

The initial tree was clean and lacked the candidate. The matching local 40-file patch passed checks except its outdated CI context; it was applied once, preserving the existing CI command and adding the new unit suite. No implementation was rebuilt wholesale.

One runtime fix lets a newly verified online download repair corrupted cache metadata for the same pack ID, while still rejecting changes to an already valid immutable cached pack. Added bounds, concurrency, revoked-after-preflight, role/held-closure, maintenance/financial, fallback, daily period/reward, repository and TR/EN widget cases. The SQL fixture helper now streams statements through stdin to avoid Windows command-line length limits; it drains output safely and keeps SQL errors private. Browser tools use actual local Auth and rendered controls, without injected game state or storage writes.

**112 unique Dart tests PASS**: 5 shared, 33 backend, 74 mobile (26 new cases plus 86 affected regressions). **111 SQL assertions PASS**, counted separately. Cross-platform/rerun executions do not inflate unique counts. Backend integration concurrency 1; mobile at most 2; heavy builds sequential. Unrelated historical Core/Content/Level Tools suites were not rerun. `test-counts.json` identifies contributing logs and resolved failures.

One financial ACK regression initially hit the existing active-intent cap because older capacity fixtures accumulated. Existing bounded expiry/archive processed 50 expired, unfunded fixture intents for each of two owners. All 1,062 canonical intent rows and five financial value/identity table digests were preserved; no financial row was deleted and no limit was relaxed. The ACK and three closure regressions then passed. Failed logs remain available.

Workspace pub get succeeded; no locked version changed or unrelated dependency upgrade occurred. The server uses the existing workspace `game_content` dependency and the Docker workspace copies it. Scoped formatting (33 Dart files), clean workspace static analysis, Android debug APK, Web release and Docker AOT passed. Original HEAD/index, 206 art SHA-256 hashes and their 45 HD subset match the baseline and Git. First 24 migration sources/lockfile match Git with checkout LF/CRLF normalization. No graphics were added or changed. Pattern and exact-known-local-server-secret checks cover APK, Web and image layers; image excludes tests/tools/env and runs non-root/read-only with bounded logs. These checks do not constitute an exhaustive secret/security audit.

## Production and platform gates

Hosted admin/role provisioning, MFA, dual approval, external TLS/ingress, operational audit policy, production contention/load and hosted CI are unverified. Android was built, not exercised on a physical device; iOS/native device builds and physical device delivery are untested. No real FCM/APNs/payment/ad provider request or activation occurred. Existing GC-33/34 provider, legal retention/refund and capacity/release gates remain open.

Local encrypted recovery uses Windows user DPAPI and owner ACLs; portable independent key recovery and loss-of-machine recovery are unverified. Restoring an older backup requires operator reconciliation of lost future config revisions/pack IDs and erasure requests; automatic global identity continuity across unknown RPO is not claimed. Operator pseudonym retention needs legal review. Web cache proof covers an already loaded application shell, not a cold offline PWA installation. There is no performance-stage or arbitrary-load acceptance.

No commit, push, reset, stash, clean, deployment or subsequent-stage work was performed. Other projects' containers/volumes were not touched.

## Final local acceptance (2026-12-06)

**8 PASS / 0 PARTIAL / 0 FAIL / 0 BLOCKED (local scope only).** Existing 112 unique Dart PASS and 111 SQL assertions remain unchanged; browser and restore continuations are not additional Dart or SQL test counts.

- `chrome-mobile-settled.log`: actual remote win and durable progress/reward; the script reached the bundled Journey step only after reload, offline replay and duplicate-reward assertions. Its bundled-stage automation error and lack of a single complete browser invocation are retained.
- `chrome-bundled-final.json`: separate fresh-browser continuation, genuine `journey-development/dense-simple` win via normal manual UI after automation timeout; saved attempt survived reload, zero JS page errors in this continuation, no injected save writes. Full automation is not claimed.
- `restore-proof-initial.json`: first isolated restore matched 16 tables but had no nonempty draft. `restore-proof-followup.json`: nonempty draft cleared, 16 matching table digests, restored roles/sessions/push registrations cleared, stale access denied, published config/packs and financial dedup preserved. Original DB not restored or reset.
- `config-cleanup-final.json`: temporary maintenance policy rolled back and known test draft cleared by a new identical published revision; history preserved.

Prior build/analysis/artifact/integrity evidence remains scoped to the unchanged runtime implementation; follow-up uses the existing build. All production/physical/hosted/portable-recovery/legal/provider gates above remain open. No claim of all-browser automation PASS, production readiness, or independent machine-loss recovery.
