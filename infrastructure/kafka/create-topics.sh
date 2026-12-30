#!/bin/bash
set -euo pipefail

BOOTSTRAP="${KAFKA_BOOTSTRAP_SERVERS:-kafka:9092}"

topics=(
  seatflow.identity.events
  seatflow.event.events
  seatflow.venue.events
  seatflow.reservation.events
  seatflow.order.events
  seatflow.payment.events
  seatflow.ticket.events
)

for topic in "${topics[@]}"; do
  /opt/kafka/bin/kafka-topics.sh --bootstrap-server "$BOOTSTRAP" --create --if-not-exists \
    --topic "$topic" --partitions 3 --replication-factor 1
done
