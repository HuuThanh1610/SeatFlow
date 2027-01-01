#!/bin/bash
set -euo pipefail

create_db() {
  local db="$1"
  local user="$2"
  local password="$3"
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres <<-EOSQL
    CREATE USER ${user} WITH PASSWORD '${password}';
    CREATE DATABASE ${db} OWNER ${user};
    REVOKE CONNECT ON DATABASE ${db} FROM PUBLIC;
    GRANT ALL PRIVILEGES ON DATABASE ${db} TO ${user};
EOSQL
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$db" <<-EOSQL
    GRANT ALL ON SCHEMA public TO ${user};
    ALTER SCHEMA public OWNER TO ${user};
    CREATE EXTENSION IF NOT EXISTS pgcrypto;
EOSQL
}

create_db "${IDENTITY_DB_NAME}" "${IDENTITY_DB_USER}" "${IDENTITY_DB_PASSWORD}"
create_db "${EVENT_DB_NAME}" "${EVENT_DB_USER}" "${EVENT_DB_PASSWORD}"
create_db "${VENUE_DB_NAME}" "${VENUE_DB_USER}" "${VENUE_DB_PASSWORD}"
create_db "${RESERVATION_DB_NAME}" "${RESERVATION_DB_USER}" "${RESERVATION_DB_PASSWORD}"
create_db "${ORDER_DB_NAME}" "${ORDER_DB_USER}" "${ORDER_DB_PASSWORD}"
create_db "${PAYMENT_DB_NAME}" "${PAYMENT_DB_USER}" "${PAYMENT_DB_PASSWORD}"
create_db "${TICKET_DB_NAME}" "${TICKET_DB_USER}" "${TICKET_DB_PASSWORD}"
create_db "${KEYCLOAK_DB_NAME:-keycloak_db}" "${KEYCLOAK_DB_USER:-keycloak_user}" "${KEYCLOAK_DB_PASSWORD:-keycloak_local_only}"
