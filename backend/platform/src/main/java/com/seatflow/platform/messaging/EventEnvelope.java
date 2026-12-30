package com.seatflow.platform.messaging;

import com.fasterxml.jackson.databind.JsonNode;
import java.time.Instant;
import java.util.UUID;

public record EventEnvelope(
        UUID eventId,
        String eventType,
        String schemaVersion,
        String producer,
        String aggregateType,
        UUID aggregateId,
        int aggregateVersion,
        Instant occurredAt,
        String correlationId,
        String causationId,
        JsonNode payload) {
}
