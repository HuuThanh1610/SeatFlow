#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_DIR="$ROOT/infrastructure/docker/compose"
ENV_FILE="$ROOT/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  cp "$ROOT/.env.example" "$ENV_FILE"
fi

compose() {
  docker compose --env-file "$ENV_FILE" \
    -f "$COMPOSE_DIR/docker-compose.yml" \
    -f "$COMPOSE_DIR/docker-compose.dev.yml" \
    "$@"
}

case "${1:-up}" in
  up)
    compose up -d
    echo "Waiting for Kafka..."
    for _ in $(seq 1 30); do
      if docker exec seatflow-kafka /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092 >/dev/null 2>&1; then
        break
      fi
      sleep 2
    done
    docker exec -i -e KAFKA_BOOTSTRAP_SERVERS=localhost:9092 seatflow-kafka bash -s < "$ROOT/infrastructure/kafka/create-topics.sh"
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
