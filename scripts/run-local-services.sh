#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi
LOG_DIR="${SEATFLOW_LOG_DIR:-$ROOT/.data/logs}"
mkdir -p "$LOG_DIR"

stop_all() {
  for pidfile in "$LOG_DIR"/*.pid; do
    [[ -f "$pidfile" ]] || continue
    kill "$(cat "$pidfile")" 2>/dev/null || true
    rm -f "$pidfile"
  done
}

start_svc() {
  local module="$1"
  local jar
  jar="$(ls "$ROOT/backend/$module"/target/"$module"-*.jar | grep -v original | head -1)"
  nohup java -jar "$jar" > "$LOG_DIR/${module}.log" 2>&1 &
  echo $! > "$LOG_DIR/${module}.pid"
  echo "started $module"
}

case "${1:-start}" in
  start)
    stop_all
    start_svc identity-service
    start_svc event-service
    start_svc venue-service
    start_svc reservation-service
    start_svc order-service
    start_svc payment-service
    start_svc ticket-service
    start_svc api-gateway
    ;;
  stop)
    stop_all
    ;;
  *)
    echo "Usage: $0 [start|stop]" >&2
    exit 1
    ;;
esac
