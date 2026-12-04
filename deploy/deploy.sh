#!/usr/bin/env bash
# Runs on the VM as root. Usage: deploy.sh <git-sha>
set -euo pipefail

VERSION="${1:?usage: deploy.sh <git-sha>}"
BASE=/opt/app
RELEASE="$BASE/releases/$VERSION"
PREVIOUS="$(cat "$BASE/current" 2>/dev/null || true)"

exec 9>"$BASE/deploy.lock"
flock -n 9 || { echo "another deployment is running" >&2; exit 1; }

start() {  # start <version>
  APP_VERSION="$1" docker compose --env-file "$BASE/app.env" \
    -f "$BASE/releases/$1/compose.prod.yaml" up -d --wait --wait-timeout 90
}

verify() {  # verify <version>: right release is running AND it can reach the database
  curl -fsS --retry 10 --retry-delay 3 --retry-all-errors http://127.0.0.1:8000/healthz \
    | grep -q "\"version\":\"$1\"" \
    && curl -fsS http://127.0.0.1:8000/readyz >/dev/null
}

docker load -i "$RELEASE/image.tar.gz"

if start "$VERSION" && verify "$VERSION"; then
  echo "$VERSION" > "$BASE/current"
  echo "deployed $VERSION"
else
  echo "release $VERSION failed its health check" >&2
  docker logs --tail 50 faultlog-app-1 >&2 || true
  if [ -n "$PREVIOUS" ] && [ "$PREVIOUS" != "$VERSION" ]; then
    echo "rolling back to $PREVIOUS" >&2
    start "$PREVIOUS" && verify "$PREVIOUS" && echo "rollback succeeded" >&2
  fi
  exit 1
fi

# Monitoring problems are reported but do not undo a healthy application release.
if [ -f "$RELEASE/monitoring/compose.yaml" ]; then
  docker compose --env-file "$BASE/app.env" -f "$RELEASE/monitoring/compose.yaml" up -d \
    || echo "WARNING: monitoring stack did not start" >&2
fi

# Keep the five newest releases and their images so the 20 GB disk does not fill.
ls -1dt "$BASE"/releases/* | tail -n +6 | while read -r old; do
  [ "$(basename "$old")" = "$(cat "$BASE/current")" ] && continue
  docker image rm "faultlog:$(basename "$old")" >/dev/null 2>&1 || true
  rm -rf "$old"
done
