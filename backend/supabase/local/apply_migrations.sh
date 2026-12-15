#!/usr/bin/env bash
# Applies backend/supabase/migrations to the local stack once Storage has
# created its schema. Idempotency is tracked in public._loloscan_migrations.
set -euo pipefail
cd "$(dirname "$0")"
for _ in $(seq 1 60); do
  docker compose exec -T db psql -U postgres -tAc "select to_regclass('storage.objects')" | grep -q objects && break
  sleep 2
done
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -c "create table if not exists public._loloscan_migrations(name text primary key, applied_at timestamptz default now())" >/dev/null
for f in ../migrations/*.sql; do
  n=$(basename "$f")
  if docker compose exec -T db psql -U postgres -tAc "select 1 from public._loloscan_migrations where name='$n'" | grep -q 1; then continue; fi
  echo "applying $n"
  docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -1 -f - < "$f"
  docker compose exec -T db psql -U postgres -c "insert into public._loloscan_migrations(name) values ('$n')" >/dev/null
done
echo "migrations up to date"
