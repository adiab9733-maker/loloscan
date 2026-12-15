#!/usr/bin/env bash
# Starts the local LoloScan Cloud stack (Docker) and runs the live Supabase
# tests against it. Usage: tools/test/supabase_local.sh [flutter test args]
set -euo pipefail
here="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$here/backend/supabase/local"
[ -f .env ] || python3 gen_env.py
docker compose up -d >/dev/null
./apply_migrations.sh
set -a; . ./.env; set +a
for _ in $(seq 1 60); do curl -sf http://localhost:54321/auth/v1/health >/dev/null && break; sleep 1; done
export LOLOSCAN_TEST_SUPABASE_URL=http://localhost:54321
export LOLOSCAN_TEST_SUPABASE_ANON_KEY="$ANON_KEY"
export LOLOSCAN_TEST_SUPABASE_SERVICE_KEY="$SERVICE_ROLE_KEY"
export LOLOSCAN_TEST_MAILPIT_URL=http://localhost:54324
(cd "$here/backend/api" && python3 -m pytest -q tests/test_live_supabase.py)
cd "$here/app"
flutter test test/cloud/supabase_live_test.dart "$@"
