# GC-29 / GC-30 / GC-31 delivery - 2026-12-04

Local development/beta implementation. Supabase Auth + PostgreSQL/RLS, Flutter/Dart client, shared pure-Dart contracts and a stateless Dart API in Docker. No hosted project/deployment, paid service, commit or push. GC-32 and design work were not started. Existing local gameplay/economy and Quayside art remain intact.

## Acceptance matrix

PASS means acceptance within the explicit local beta policy below; it does not certify a hosted production service or untested platform.

| Task | Status | Implementation and evidence |
|---|---|---|
| GC-29.01 identity/profile | PASS | `online_account.dart`, `online_local_data.dart`: explicit phases, versioned owner bindings, local leases/epochs; account and cloud tests. |
| GC-29.02 real Auth | PASS | Real GoTrue anonymous/signup/confirmation/password/login/logout/refresh/recovery; Mailpit confirmation and recovery; `local_auth_test.dart`. Google/Apple capability is disabled without credentials. |
| GC-29.03 guest linking/import | PASS | Real anonymous-to-email UUID continuity, conflicting identity refusal, explicit preview/import and bounded local backup; no automatic multi-account copy or reward-ID regeneration. |
| GC-29.04 session security | PASS | Native secure storage, SDK PKCE/refresh, verified getUser plus issuer/audience/expiry/subject and live DB session; queued interactive operations fence late login/logout; stale callback tests. |
| GC-29.05 schema/RLS/deletion | PASS | Migrations 001-009, default-deny private tables, least-privilege RPCs; two-owner/unauth tests, 14 SQL assertions, actual self-only deletion endpoint tests. |
| GC-29.06 UI/integration | PASS | Minimal TR/EN account controls, real Chrome login and normal game, real Auth tests and offline unit/widget coverage; platform exclusions below. |
| GC-30.01 envelope | PASS | Owner/schema/content/policy/revision/parent/operation/checksum/size/server-time contracts; real progression/daily/receipt and compacted Endless snapshot restore. |
| GC-30.02 atomic upload | PASS | PostgreSQL owner lock/CAS, exact operation receipts, durable local pending before POST; duplicate, mismatch, concurrent devices, timeout retry and local failure tests. |
| GC-30.03 conflict/restore | PASS | Explicit local/cloud choice and backup; atomic local snapshot + sync metadata, preferences retained; no numerical or journal merge; stale owner/session restore tests. |
| GC-30.04 offline/quota | PASS | Local-first, settlement coalescing, bounded retries, explicit errors, no per-move uploads; actual offline/reconnect Chrome flow and size/capacity assessment below. |
| GC-30.05 receipts/time | PASS | Existing 4096 exact-claim fail-closed ceiling preserved under the allowed safe fallback; daily high-water retained; server UTC independent of device daily clock. See concrete archival blocker below. |
| GC-30.06 UI/integration | PASS | TR/EN states/last success/retry/restore; two actual Chrome contexts, real database/AppSession integration, conflict/reconnect and duplicate reward protection. |
| GC-31.01 issued runs | PASS | Authenticated server-generated UUID/secure seed, fixed beta policy/fingerprint and DB UTC expiry; no client-authoritative config, score or initial state. |
| GC-31.02 actual replay | PASS | Existing Core GameEngine/EndlessJournal in bounded isolate; full ordered transcript, initial fingerprint, exact command roundtrip and terminal validation; native/Chrome contracts and real HTTP replay. |
| GC-31.03 transactions/abuse | PASS | Owner/op/digest/lease fencing, atomic receipt/best, global DB budgets/replay slots, expiry/body/CPU limits, CORS and safe errors; real endpoint tests and separate service-only highest/tie transaction fixtures. |
| GC-31.04 leaderboard | PASS | Single partitioned policy, bounded pages, own best/rank, deterministic ties, indexed sorting, safe Captain pseudonyms; no private UUID/email/save output. |
| GC-31.05 client ranked | PASS | Opt-in real HarborSession and existing renderer, eligibility/start/pending/retry/rejected/expired/verified/leaderboard; no personal XP or currency settlement. |
| GC-31.06 real verification | PASS | Actual local Auth/Postgres/Dart/Docker + Chrome play-submit-verified-reload; Docker restart preserves result. Security/negative contracts tested; exclusions below. |

## Trust and persistence

Personal offline Journey stars/XP/wallet, exact receipts, achievements, daily state, personal records and Endless journal are private backup data, not verified economy, IAP entitlement or leaderboard evidence. Import/restore never creates an authoritative online reward. Ranked awards no XP/currency/reward and introduces no premium currency. A later economy/purchase implementation needs server authority and independent purchase validation; it was not begun here.

Local guest identity stays intact. Online identity and local profile binding are separate, explicit and owner-bound. Starting the app never creates a remote anonymous account automatically. Anonymous users are warned that account/device loss is not recoverable without linking. Existing remote data produces a CAS conflict, not an automatic merge. The client retains at most two recovery backups. Device sound/preferences are not overwritten by cloud restore.

Snapshot checksum detects integrity differences, not cheating. Preserve opaque nested checkpoint JSON order: Core's existing checkpoint codec relies on its serialization order. The cloud stores exact bounded UTF-8 text, validates it separately, and never rewrites Core's codec. Restore validates progression/daily/real Endless replay before one serialized local write; this write includes revision and checksum. Old/future/corrupt/foreign snapshots do not erase current state.

Supabase verifies JWT signature through Auth `getUser`; decoding alone is never authorization. API additionally checks issuer/audience/expiry/subject/session and live `auth.sessions`, including immediate logout revocation. Service-role credentials exist only in ignored server environment; Flutter receives a publishable/anon key, never service-role. Requests use the verified subject, never a supplied email/owner. TLS is required outside exact development loopback/internal hosts. Auth/API requests fence owner and session generations; explicit logout also serializes behind an in-flight password operation so late SDK results cannot resurrect the account.

Native sessions use `flutter_secure_storage`. Web uses the SDK browser local storage: XSS can read tokens. A production web deployment needs a strict CSP, dependency review, safe redirects and no untrusted script/content. No password/token/OTP/recovery URL is logged. Native deep-link schemes and Android loopback-only debug cleartext config are present; physical persistence/deep-link behavior is not certified here.

### RLS/access matrix

All private tables enable RLS and revoke client table access. No public Storage bucket is used. All SECURITY DEFINER functions use fixed search paths and qualified objects.

| Actor | Owner mapping/private cloud | Ranked writes | Public-safe leaderboard |
|---|---|---|---|
| Unauthenticated anon role | Denied | Denied | API requires eligible identity |
| Authenticated anonymous user | Own owner-bound RPC only | Denied by API | Denied by API |
| Confirmed permanent A | Own RPC; B inaccessible | Verified API replay only | Bounded safe projection + own rank |
| Confirmed permanent B | Cannot read/write A | Cannot submit/status A's run | Same safe projection |
| API service credential | Narrow private RPCs and Auth admin self-delete | Issue/lease/finish transaction | Safe projection |

Account deletion requires authenticated `DELETE /v1/account` with exactly `{"confirm":true}`. Body owner overrides are rejected. Auth deletion cascades mappings/cloud/ranked state; another account remains intact. Local game data remains on the device. If deletion succeeds but its acknowledgement is lost, subsequent credentials may be rejected with 401; the client does not falsely report a second success. No hosted retention/legal policy or production audit is claimed.

## Cloud/replay resource policy

Cloud: 2 MiB raw UTF-8 snapshot, three server revisions, 256 exact operation receipts per owner. New operations fail closed at the cap; existing exact retries still succeed. No unsafe receipt eviction. Existing Core 4096 reward/claim ceiling is unchanged. General receipt archival is blocked because old imported snapshots and arbitrary stable claim IDs can replay previously paid claims unless a provable monotonic closure or authoritative exact ledger exists. Deleting receipts would reopen claims. Pending/claimable rewards stay intact; the safe next implementation needs such a proof/ledger, not a lossy summary. No new economy was implemented.

Coalesce changes for two seconds after settlements/explicit saves; same checksum is not uploaded. Retry at most four times with exponential jitter. Foreground/login/manual sync are triggers; no per-move writes, periodic polling or keep-alive service. HTTP 429, server error, timeout, quota, expired identity, oversized/corrupt data and conflict remain distinguishable. No compression/decompression attack surface is introduced. Cloud reads: 240 global/30 owner per minute; writes: 120 global/16 owner. Error-returning RPCs commit budget counters rather than roll them back on validation exceptions.

Ranked beta `ranked-endless-beta-v1`: ordinary finite Endless, exactly 12 shipped cargo, full transcript <=128 commands, JSON <=262144 bytes, nesting <=12, <=20000 nodes, strings <=65536. Client assistance, paid help, undo, checkpoint restore and time scoring are disabled. Five advanced mechanic combinations are not enabled for this ranked policy; normal offline Core mechanics remain unchanged and covered by existing tests. Server replays real commands with a 750 ms budget and a two-second isolate kill boundary. Pause/resume lifecycle commands are supported; malformed/reordered/ignored-field/foreign/seed/config/score/checkpoint submissions fail closed. Unknown/timeout never means verified. Replay verifies rules, not absence of bots.

Run expiry: 15 minutes by database UTC. API: eight in-flight requests per process, global pre-auth 180/minute plus owner 60/minute. Start: global30/owner3 per minute; submit global30/owner8. Two global database replay leases (10-second expiry) fence stale workers; session is rechecked before result commit. One transaction writes run receipt and best score; greater score replaces best, equal score retains first timestamp; final order adds stable owner tie-break. Separate service-only transaction fixtures verify highest/tie behavior; browser and other endpoint tests submit genuine Core transcripts, never synthetic scores.

At most 64 runs per owner / 5000 global; expired run cleanup after seven days is request-driven. No transcript is stored after replay; retain operation/digest/result audit metadata under those caps. Deleted run IDs cannot be issued by clients and cannot be submitted again. Best scores persist until account deletion. Rate buckets expire with request-driven cleanup after one day. No idle worker, Redis, broker, Kubernetes or scheduled job.

### Measured size and free capacity assumptions

The real integration snapshot contains Journey 95 XP/90 credits, receipts/daily state and six actual Endless shipments followed by 151 pulse-time commands producing a real compacted journal. Encoded payload: **29,668 bytes**. Three payload copies are 89,004 bytes, before SQL/index/Auth overhead. Compression is not assumed.

Illustrative planning only: reserve 100 MiB for app data; assume 256 operation receipts at 512 bytes each and a 2x overhead factor. Approximate per-owner budget is `(89004 + 131072) * 2 = 440152` bytes, about 238 owners within that deliberately smaller budget. This is not measured database capacity. A maximum-size owner consumes 6 MiB for payload versions alone, reducing practical capacity sharply; fail-closed caps still apply.

Supabase Free currently lists 500 MB database, 50k MAU, 5 GB egress, 1 GB object storage, two active projects and inactivity pausing; these are changing plan limits, not a capacity guarantee. No hosted resources were created. Render Free can sleep after 15 idle minutes, has cold starts and ephemeral disks, and shares 750 instance hours per workspace/month; suspension/quota and outages must be tolerated. No uptime or unlimited free hosting promise.

References: [Supabase local development](https://supabase.com/docs/guides/local-development), [anonymous Auth](https://supabase.com/docs/guides/auth/auth-anonymous), [signing keys](https://supabase.com/docs/guides/auth/signing-keys), [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), [Supabase pricing](https://supabase.com/pricing), [Render Free](https://render.com/docs/free).

## Local setup and validation

See [server README](../apps/game_server/README.md) and `tools/start_local_backend.ps1` for exact local commands, ignored config generation, migration and Docker run options, browser build, real tests and an optional future Free beta deployment checklist (not executed). SDK unchanged; CLI 2.75.0 pinned for TOML compatibility. Necessary Flutter dependencies: Supabase 2.18.3, secure storage 11.2.0 and HTTP; pure Dart shared contracts depend on Core/crypto, no platform dependency enters Core.

Local project/network: `sail-solve-gc29` / `sail-solve-gc29-loopback`. PostgreSQL 54322, Supabase 54321, Mailpit 54324, native test API 8088, Docker API 8089, web 8767; published ports bind 127.0.0.1. Only this task's DB/Kong/mail containers are recreated to correct CLI all-interface bindings, retaining volumes; other projects/volumes are untouched. No database reset was needed. Five essential Supabase containers only; Studio/Storage/Realtime/analytics/functions/pooler excluded. Docker API uses an unprivileged AOT binary, read-only filesystem, 256 MiB/one CPU/64 PIDs, dropped capabilities and bounded tmpfs. API has PORT and `/health`, stores durable data only in PostgreSQL.

### Final verification

See [evidence index](verification/gc29-gc31/README.md). Native and Chrome executions are counted separately; reruns are not added. SQL assertions and real application smoke are listed independently. Final successful counts: **1030 native + 61 Chrome = 1091 Dart test executions**, plus 14 SQL assertions and the actual two-context Chrome flow. Mobile full suite: 386/386 with concurrency 2. No rerun double-counting.

Real Chrome uses independent contexts and actual account/UI commands: earn Journey 95XP/90credits, explicit bind/upload, second-device restore, divergent rename/conflict and explicit cloud choice, offline local save/reconnect, server-issued 12-cargo ranked play, submit/verified/leaderboard, actual Docker API restart/reload. No fake score or game-storage injection. Verified run produces zero private XP/currency delta and zero per-move cloud writes; no JavaScript errors.

NOT_TESTED: physical Android encrypted storage/deep links/audio/haptics, iOS build/device, real Google/Apple OAuth, external production email delivery, hosted TLS/Render uptime/quota behavior and production security audit. Real local Mailpit email and Chrome tests are PASS; these do not establish external email delivery or native device behavior. Production additionally needs abuse monitoring/retention review, operational backups, provider/SMTP configuration, appropriate hosted secrets/redirects/CSP and a security review. Private local economy remains untrusted online.

## Workspace integrity and changed files

Initial branch `develop`, HEAD `7dfe7e7a60ee55a8209bf5d61a27be8836d4ca82`; existing GC-26-28 modifications/untracked files preserved. No staging, commit, push, stash/reset/clean or remote deployment. Final git/art checks are in the evidence directory; all 45 HD assets must match initial SHA-256. No gameplay/Core source or art was rewritten.

New source groups: `apps/game_server/{bin,lib,test,tool,Dockerfile,docker-workspace.yaml,README.md}`, `packages/backend_contracts/{lib,test,pubspec.yaml}`, `supabase/{config.toml,migrations,tests,seed.sql,.gitignore}`, mobile online account/cloud/ranked application/infrastructure/screens/tests and real `backend_test`, local setup/Chrome tools. Existing integration changes are limited to workspace/mobile dependency manifests/lock, app/session/local-data/profile/auth entry points, TR/EN generated localization, Android network/deep-link config, iOS callback scheme, env/ignore files and these docs. Task file inventory: `verification/gc29-gc31/task-files.txt`; Dart formatting inventory: `verification/gc29-gc31/task-dart-files.txt`; final working tree inventory retains earlier user work separately via the before snapshot.
