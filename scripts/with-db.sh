#!/usr/bin/env bash
set -euo pipefail

if [ $# -eq 0 ]; then
  echo "usage: scripts/with-db.sh <command...>" >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
eval "$(node "$root/scripts/db-env.mjs" "$root")"
compose=(docker compose -f "$root/docker-compose.yml" -p "$COMPOSE_PROJECT_NAME")

trap '"${compose[@]}" down -v --remove-orphans >/dev/null 2>&1 || true' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "with-db: $COMPOSE_PROJECT_NAME on 127.0.0.1:$MIRADOR_DB_PORT" >&2
"${compose[@]}" up -d --wait db
MIRADOR_DB_UP=1 "$@"
