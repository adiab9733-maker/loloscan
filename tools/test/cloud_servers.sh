#!/usr/bin/env bash
# Starts real local WebDAV (wsgidav) and S3 (moto) servers for the cloud
# contract tests, then runs them. Requires: pip install wsgidav cheroot "moto[server]"
set -euo pipefail
WORK=$(mktemp -d)
mkdir -p "$WORK/dav"
cat > "$WORK/wsgidav.yaml" <<YAML
host: 127.0.0.1
port: 18081
provider_mapping: {"/": "$WORK/dav"}
http_authenticator: {accept_basic: true, accept_digest: false, default_to_digest: false}
simple_dc: {user_mapping: {"*": {"tester": {"password": "secret-app-password"}}}}
verbose: 1
YAML
wsgidav --config "$WORK/wsgidav.yaml" >"$WORK/dav.log" 2>&1 &
DAV=$!
moto_server -p 18082 >"$WORK/s3.log" 2>&1 &
S3=$!
trap 'kill $DAV $S3 2>/dev/null; rm -rf "$WORK"' EXIT
for _ in $(seq 1 50); do
  curl -s -o /dev/null http://127.0.0.1:18082 && curl -s -o /dev/null http://127.0.0.1:18081 && break
  sleep 0.2
done
export LOLOSCAN_TEST_WEBDAV_URL=http://127.0.0.1:18081
export LOLOSCAN_TEST_S3_URL=http://127.0.0.1:18082
cd "$(dirname "$0")/../../app"
flutter test test/cloud "$@"
