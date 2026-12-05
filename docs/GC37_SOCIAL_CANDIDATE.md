# GC-37 — Friends and social leaderboard candidate

Base: `develop` / `92cefb16fe20b91470734979dc91f42c9e61681b` (GC-34). Static patch, **NOT_TESTED**. No local Dart/Flutter/PostgreSQL SDK was available to the patch author. Do not report PASS from `git apply` alone.

## Scope and design choices

- Social features are optional, authenticated and invite-only. No directory, email search, address-book upload, presence, chat, friend gifts, paid advantages, push notifications, remote config or new assets. The existing Ranked entry screen links to a minimal TR/EN Friends screen; final visual design is deferred. Names are generated pseudonyms derived from independent random public IDs (not Auth IDs). The private random invite code can be copied or rotated; it is not returned to peers. Rotation does not affect existing relationships.
- One unordered edge per account pair; simultaneous/crossed requests do not auto-accept. Only the receiver can accept/decline. Sender can cancel, either friend can remove. Accept binds the current edge UUID, so delayed actions cannot accept a replacement request. Explicit user refresh is the recovery for ambiguous responses; social actions are desired-state operations, not financial exact-receipt commands. A repeated send after a request has been removed is a new request. No automatic retry loop.
- Blocks are directional and suppress both directions of invitation and existing relationships; only the blocker may unblock. Opt-out removes the profile/invite and connections but retains blocks against the Auth account so opt-out/rejoin cannot evade them. Re-enable permits managing one's own retained blocks. Auth closure purges profile/edges/blocks even for held financial accounts; final Auth deletion also has FK cascades. Existing global opt-in ranked leaderboard is unchanged; blocking is scoped to social relationships/friends board, not global ranked visibility.
- Friend board contains own and accepted friends' existing server-verified `ranked_best` scores, ranked within that cohort using existing score/date/owner tie order. It does not include pending, blocked, disabled or unrelated accounts. No friend score writer, offline progression import or new replay policy.
- Private social tables use default-deny RLS and no direct client/service table access. Service-only RPC verifies actor/session in SQL, rechecks active subjects under ordered pair locks, and uses a bounded transaction mutation lock. Actor comes from existing API JWT/GoTrue verification; no client owner parameter. Current common API budgets/size/deadline limits remain. Social endpoints: GET `/v1/social`; POST `/v1/social/action` with `action` and optional opaque UUID `target`. Responses use bounded projections. No PII or payload logging added.
- Development quotas (not commercial decisions): 50 total connections per account, 20 incoming and 20 outgoing pending, 100 outgoing blocks, 10,000 enabled profiles, 20,000 edges and 20,000 blocks globally; owner/global social budgets 30/240 per minute under existing common API budgets. New profile/edge admission stops at 350,000,000 DB bytes; removals/rotations/blocking remain available subject to block quotas. No unlimited poll/cache/queue. Global mutation lock intentionally favors correctness at local-beta scale; measure contention before production.
- Mobile keeps only an in-memory current-owner projection, explicit refresh and one request at a time; account/session epoch change discards it. No social data is added to personal/cloud saves. Shared contracts and game rules unchanged. Localized text in screen is deliberately minimal; central l10n integration may be done by the validator if appropriate.

## Required validation (not executed by patch author)

Apply against clean base. Preserve original 22 migrations, financial data and all art (206 total/45 HD). Use existing isolated local DB and additive migration 023; never reset or delete financial receipts. Run scoped Dart formatting and analyzer. Verify new schema/SQL queries against actual PostgreSQL; run the strict pgTAP runner, including social RLS and prior affected SQL. Run the new social unit/integration tests, including real ranked replay through local HTTP and Auth; verify concurrent sends, exact edge identity, invite rotation, block, opt-out/rejoin, closure and revoked sessions. The candidate's integration test starts its own loopback Dart server using real local Supabase, not a provider fixture. Add missing boundary cases (owner/global cap, inbound/outbound cap, blocked peer opt-out/rejoin, close-vs-send race, held closure) as necessary. Do not seed public scores from client JSON. Run social controller and affected ranked/navigation/mobile/auth regressions; add widget and actual Chrome A/B social flow with account switch; prove no private identifiers, invite leakage, or stale data. Run affected server/ranked/closure tests against the actual final source, build Android debug, Web release and Docker AOT sequentially. Verify actual API restart preserves graph and closure removes it. Include social tables in restore/capacity review; no broad historical audit or old unrelated suites. Physical iOS/Android and hosted CI remain unverified unless actually run.

Suggested PowerShell from repo root after apply:

```powershell
& .\tools\start_local_backend.ps1
Push-Location apps/game_server
dart test test/social_api_unit_test.dart test/social_integration_test.dart --concurrency 1 --timeout 60s
Pop-Location
python tools/run_sql_checks.py --container supabase_db_sail-solve-gc29
Push-Location apps/mobile
flutter test test/social_controller_test.dart --concurrency 2
Pop-Location
dart analyze --fatal-infos
```

Existing native API on 8088 must be restarted with its existing ignored local configuration before running existing real local ranked tests. Never print credentials. Format only changed Dart files. No production provider calls, paid services, deployment, commit/push, DB reset or unrelated stages. Preserve historical results; report actual current unique case counts and remaining gaps. Update roadmap and create `docs/GC37_SOCIAL_SYSTEM.md` and `docs/verification/gc37/README.md` on actual delivery.
