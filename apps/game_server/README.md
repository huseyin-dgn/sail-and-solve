# Local backend

Requires the existing Flutter/Dart SDK, Node/npm, Python and a running Docker-compatible runtime. All commands below are local. No account/project creation at a hosted provider, `supabase link`, `db push`, Render deployment or paid SMTP is needed.

From the repository root, PowerShell:

```powershell
tools/start_local_backend.ps1 -PrepareBrowser -BuildApi
```

`-PrepareBrowser` creates a real, locally confirmed test account through Auth/Mailpit and writes ignored `.local/ui-user.json`, `.local/mobile-defines.json`, `.local/api.env`. It never prints passwords or keys. For non-test use, prepare the server environment from `.env.example` with local `supabase status -o json`; keep service credentials on the API side only. The local CLI is pinned to 2.75.0 for the requested `config.toml` format; the Flutter SDK remains unchanged. The current CLI v3 format differs and is not silently adopted.

The setup uses project `sail-solve-gc29`, one isolated network and five Supabase containers: PostgreSQL, GoTrue Auth, PostgREST, Kong and Mailpit. Studio, Storage, Realtime, analytics, functions and pooling services are disabled/excluded. The loopback helper compensates for CLI v2's explicit all-interface bindings, preserving existing named volumes. It only recreates this task's DB/Kong/mail containers if necessary; it never resets or removes a database volume or another project's containers. The native Dart API binds 127.0.0.1:8088 for tests; the Docker API maps 127.0.0.1:8089 to its PORT 8080. Mailpit is at 127.0.0.1:54324.

```powershell
# In apps/game_server, with server variables from ignored local configuration:
C:\dev\flutter\bin\dart.bat run bin/server.dart
C:\dev\flutter\bin\dart.bat test
# From root, SQL/RLS checks against the fixed task container:
Get-Content supabase/tests/rls.sql -Raw | docker exec -i supabase_db_sail-solve-gc29 psql -U postgres -d postgres -v ON_ERROR_STOP=1
# Browser build in apps/mobile:
C:\dev\flutter\bin\flutter.bat build web --release --dart-define-from-file=../../.local/mobile-defines.json
# Root, separate terminal:
python -m http.server 8767 --bind 127.0.0.1 --directory apps/mobile/build/web
python tools/backend_chrome_smoke.py
# Real AppSession two-device/compaction integration, in apps/mobile:
C:\dev\flutter\bin\flutter.bat test backend_test/cloud_integration_test.dart
```

The default mobile build has no online configuration and remains fully local. Supply only `SUPABASE_URL`, `SUPABASE_ANON_KEY` (public) and `GAME_API_URL` to configure online features. Never supply a service-role key to Flutter. Android debug permits HTTP only for localhost/emulator addresses; release/hosted traffic requires HTTPS. Native callback: `io.sailandsolve://auth-callback`; local web redirect allowlist is limited to 127.0.0.1:8767. iOS/device/provider verification was not performed.

API v1: `GET /health`; authenticated `DELETE /v1/account` with exactly `{"confirm":true}`; verified permanent accounts only for `POST /v1/runs/start`, `POST /v1/runs/submit`, `GET /v1/runs/<id>`, `GET /v1/leaderboard?limit=20&offset=0`. Client JSON is bounded; CORS origins are explicit. Ranked data is replayed using the shared Dart Core, not SQL/JS game logic. Storage is PostgreSQL; the API container is unprivileged/read-only and stateless. No Redis, worker service, scheduled keep-alive or hosted deployment exists.

Future optional Render Free beta setup (not executed): manually create a Free Docker web service from this Dockerfile, configure server-only Supabase variables and exact HTTPS CORS/JWT issuer, use Render's assigned PORT and `/health`. Keep PostgreSQL/Auth on the selected Supabase project. Review current free quotas, email/provider setup and security requirements first. Free instances can sleep, have cold starts and ephemeral disks; this API stores no durable state on disk. Do not configure a keep-alive job. A hosted domain, production secrets, external SMTP and OAuth credentials have intentionally not been provisioned.

Full trust boundary, conflict/replay/receipt limits and validation results: [GC29–GC31 handoff](../../docs/GC29_GC31_AUTH_SYNC_LEADERBOARD.md).


## GC-32 / GC-33 development store

The normal router now exposes authenticated verified-permanent-account `GET /v1/store/catalog`, `GET /v1/store/wallet?offset=0`, `GET /v1/store/status/<intent>`, `POST /v1/store/intents` (`operation`, `product=verified-hint`, `policy=1`), `POST /v1/store/purchase` (`intent`), and `POST /v1/store/consume` (`entitlement`, `operation`, `target`, `revision`, `fingerprint`, `mode=personal-endless`). No client amount/owner/provider-grant capability is accepted. Provider callbacks, IAP/ad intent routes and fixture credit routes are not registered in this runtime. Setting MONETIZATION_FIXTURES=true aborts startup.

All new accounts start at zero server credits. For an explicit isolated UI fixture only, in apps/game_server, run `dart run tool/prepare_local_ui.dart`, then `dart run tool/prepare_commerce_ui.dart`. The latter creates one service-only test grant of 25 development server credits in the existing task project. It is NOT a verified Play purchase and never runs from a Flutter build. No real payment, ad request, provider project or hosted endpoint is needed. Real signed SSV and Play HTTP fixture tests live under test/; fixture keys and HTTP routes are excluded from the Docker source COPY/entrypoint. Ordinary personal game rewards still come from real Core gameplay.

Run new server tests with `dart test --concurrency 1 --timeout 60s`; mobile with `flutter test --concurrency 2`; real AppSession/cloud/store integration with `flutter test backend_test --concurrency 1`. Run package compilers/builds sequentially. `python tools/store_chrome_smoke.py` from root exercises the real release UI and the actual API/DB; its server balance source is the explicitly labeled fixture above, while its personal credit is earned by actual Journey play. Keep credentials in ignored .local files only.

Paid provider production readiness is BLOCKED/PARTIAL, not certified by local fixtures. Apple verification is explicitly unavailable; Google/AdMob paths remain unregistered. No token/private key/SSV fixture root is accepted via env. Financial account deletion requires retention/refund review and preserves all pending receipts; automated paid-account closure is not implemented. See [store/monetization handoff](../../docs/GC32_GC33_STORE_MONETIZATION.md).
