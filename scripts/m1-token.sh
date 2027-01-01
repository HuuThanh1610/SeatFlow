#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "$ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT/.env"
  set +a
fi

USER_NAME="${1:-attendee}"
PASSWORD="${2:-Attendee_local_1}"
KEYCLOAK_PORT="${KEYCLOAK_PORT:-8180}"
CLIENT_ID="${KEYCLOAK_TEST_CLIENT_ID:-seatflow-m1-test}"
CLIENT_SECRET="${KEYCLOAK_TEST_CLIENT_SECRET:-m1_test_local_only}"

curl -fsS -X POST "http://localhost:${KEYCLOAK_PORT}/realms/seatflow/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "grant_type=password" \
  --data-urlencode "client_id=${CLIENT_ID}" \
  --data-urlencode "client_secret=${CLIENT_SECRET}" \
  --data-urlencode "username=${USER_NAME}" \
  --data-urlencode "password=${PASSWORD}"
echo
