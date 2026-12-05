param([switch]$BuildApi,[switch]$PrepareBrowser)
$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path $PSScriptRoot -Parent
Push-Location $taskRoot
try {
    if (-not (Select-String -LiteralPath 'supabase/config.toml' -Pattern '^project_id = "sail-solve-gc29"$' -Quiet)) {
        throw 'Unexpected local project. Refusing to operate on another database.'
    }
    New-Item -ItemType Directory -Force '.local' | Out-Null
    $ErrorActionPreference = 'Continue' # CLI v2 prints successful informational output on stderr.
    docker info *> '.local/docker-info.log'
    if ($LASTEXITCODE -ne 0) { throw 'Start Docker Desktop or a compatible free Docker runtime first.' }
    docker network inspect sail-solve-gc29-loopback *> '.local/network.log'
    if ($LASTEXITCODE -ne 0) {
        docker network create -o com.docker.network.bridge.host_binding_ipv4=127.0.0.1 sail-solve-gc29-loopback | Out-Null
    }
    npm.cmd exec --yes --package=supabase@2.75.0 -- supabase start --network-id sail-solve-gc29-loopback `
        -x studio,storage-api,imgproxy,realtime,edge-runtime,logflare,vector,supavisor,postgres-meta *> '.local/start.log'
    npm.cmd exec --yes --package=supabase@2.75.0 -- supabase status -o json > '.local/supabase-status.json' 2> '.local/status-errors.txt'
    $ErrorActionPreference = 'Stop'
    # Docker Desktop Python must be available; this changes only task containers,
    # retaining named volumes. It never resets a database or removes a volume.
    python tools/local_supabase_loopback.py
    if ($LASTEXITCODE -ne 0) { throw 'Loopback isolation failed. Inspect the task containers before continuing.' }
    python tools/harden_local_auth.py
    if ($LASTEXITCODE -ne 0) { throw 'Local Auth hardening failed.' }
    $ErrorActionPreference = 'Continue'
    npm.cmd exec --yes --package=supabase@2.75.0 -- supabase migration up --local *> '.local/migrations.log'
    if ($LASTEXITCODE -ne 0) { throw 'Local migrations failed; see ignored .local/migrations.log.' }
    $ErrorActionPreference = 'Stop'
    $taskHealth = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:54321/auth/v1/health'
    if ($taskHealth.StatusCode -ne 200) { throw 'Local Auth health check failed.' }
    if ($PrepareBrowser) {
        Push-Location apps/game_server
        try {
            & C:\dev\flutter\bin\dart.bat run tool/prepare_local_ui.dart
            if ($LASTEXITCODE -ne 0) { throw 'Local browser fixture preparation failed.' }
        } finally { Pop-Location }
    }
    if ($BuildApi) {
        if (-not (Test-Path -LiteralPath '.local/api.env')) { throw 'Prepare the ignored server environment first; see server README.' }
        docker build -f apps/game_server/Dockerfile -t sail-solve-game-server:gc34 . *> '.local/api-build.log'
        if ($LASTEXITCODE -ne 0) { throw 'API Docker build failed.' }
        $taskContainer = docker ps -aq --filter 'name=^sail-solve-api-gc29$'
        if ($taskContainer) { docker stop sail-solve-api-gc29 | Out-Null; docker rm sail-solve-api-gc29 | Out-Null }
        docker run -d --name sail-solve-api-gc29 --network sail-solve-gc29-loopback --env-file .local/api.env `
            -p 127.0.0.1:8089:8080 --read-only --tmpfs /tmp:rw,noexec,nosuid,size=16m --memory=256m --cpus=1 `
            --log-driver local --log-opt max-size=5m --log-opt max-file=3 --pids-limit=64 --cap-drop=ALL --security-opt=no-new-privileges sail-solve-game-server:gc34 | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Local API container failed to start.' }
    }
    Write-Output 'Local Supabase ready. API: 127.0.0.1:54321; local test email: 127.0.0.1:54324. No hosted deployment.'
} finally { Pop-Location }
