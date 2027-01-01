#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_DIR="$ROOT/infrastructure/docker/compose"
ENV_FILE="$ROOT/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  cp "$ROOT/.env.example" "$ENV_FILE"
fi

set -a
# shellcheck disable=SC1091
source "$ENV_FILE"
set +a

compose() {
  docker compose --env-file "$ENV_FILE" \
    -f "$COMPOSE_DIR/docker-compose.yml" \
    -f "$COMPOSE_DIR/docker-compose.dev.yml" \
    "$@"
}

case "${1:-up}" in
  up)
    compose up -d postgres
    echo "Waiting for PostgreSQL..."
    for _ in $(seq 1 30); do
      if docker exec seatflow-postgres pg_isready -U "${POSTGRES_SUPERUSER:-postgres}" >/dev/null 2>&1; then
        break
      fi
      sleep 1
    done
    echo "Ensuring Keycloak database exists..."
    docker exec -i seatflow-postgres psql -U "${POSTGRES_SUPERUSER:-postgres}" -d postgres -v ON_ERROR_STOP=1 <<EOSQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '${KEYCLOAK_DB_USER:-keycloak_user}') THEN
    CREATE USER ${KEYCLOAK_DB_USER:-keycloak_user} WITH PASSWORD '${KEYCLOAK_DB_PASSWORD:-keycloak_local_only}';
  END IF;
END
\$\$;
SELECT 'CREATE DATABASE ${KEYCLOAK_DB_NAME:-keycloak_db} OWNER ${KEYCLOAK_DB_USER:-keycloak_user}'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${KEYCLOAK_DB_NAME:-keycloak_db}')\gexec
GRANT ALL PRIVILEGES ON DATABASE ${KEYCLOAK_DB_NAME:-keycloak_db} TO ${KEYCLOAK_DB_USER:-keycloak_user};
EOSQL
    docker exec -i seatflow-postgres psql -U "${POSTGRES_SUPERUSER:-postgres}" -d "${KEYCLOAK_DB_NAME:-keycloak_db}" -v ON_ERROR_STOP=1 <<EOSQL
GRANT ALL ON SCHEMA public TO ${KEYCLOAK_DB_USER:-keycloak_user};
ALTER SCHEMA public OWNER TO ${KEYCLOAK_DB_USER:-keycloak_user};
EOSQL
    compose up -d
    echo "Waiting for Kafka..."
    for _ in $(seq 1 30); do
      if docker exec seatflow-kafka /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092 >/dev/null 2>&1; then
        break
      fi
      sleep 2
    done
    docker exec -i -e KAFKA_BOOTSTRAP_SERVERS=localhost:9092 seatflow-kafka bash -s < "$ROOT/infrastructure/kafka/create-topics.sh"
    echo "Waiting for Keycloak..."
    for _ in $(seq 1 40); do
      if curl -fsS "http://localhost:${KEYCLOAK_PORT:-8180}/realms/seatflow" >/dev/null 2>&1; then
        break
      fi
      sleep 3
    done
    ;;
  down)
    compose down
    ;;
  clean)
    compose down -v
    ;;
  *)
    echo "Usage: $0 [up|down|clean]" >&2
    exit 1
    ;;
esac
