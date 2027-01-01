#!/usr/bin/env bash
set -euo pipefail

check() {
  local name="$1"
  local url="$2"
  if curl -fsS "$url" >/dev/null; then
    echo "OK  $name"
  else
    echo "FAIL $name ($url)" >&2
    return 1
  fi
}

docker exec seatflow-postgres pg_isready -U postgres
docker exec seatflow-kafka /opt/kafka/bin/kafka-broker-api-versions.sh --bootstrap-server localhost:9092 >/dev/null
docker exec seatflow-redis redis-cli -a redis_local_only ping | grep -q PONG
curl -fsS "http://localhost:${KEYCLOAK_PORT:-8180}/realms/seatflow" >/dev/null
echo "OK  postgres"
echo "OK  kafka"
echo "OK  redis"
echo "OK  keycloak"

for port in 8080 8081 8082 8083 8084 8085 8086 8087; do
  check "http-$port" "http://localhost:$port/actuator/health"
done
