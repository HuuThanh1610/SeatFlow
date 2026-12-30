package com.seatflow.platform.messaging;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.seatflow.platform.SeatFlowPlatformProperties;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.annotation.Transactional;

public class OutboxPublisher {

    private static final Logger log = LoggerFactory.getLogger(OutboxPublisher.class);

    private final JdbcTemplate jdbcTemplate;
    private final KafkaTemplate<String, String> kafkaTemplate;
    private final ObjectMapper objectMapper;
    private final SeatFlowPlatformProperties properties;

    public OutboxPublisher(
            JdbcTemplate jdbcTemplate,
            KafkaTemplate<String, String> kafkaTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        this.jdbcTemplate = jdbcTemplate;
        this.kafkaTemplate = kafkaTemplate;
        this.objectMapper = objectMapper;
        this.properties = properties;
    }

    @Scheduled(fixedDelayString = "${seatflow.messaging.poll-interval-ms:1000}")
    @Transactional
    public void publishBatch() {
        List<Map<String, Object>> rows = jdbcTemplate.queryForList(
                """
                SELECT id, aggregate_type, aggregate_id, event_type, event_version, payload, occurred_at
                FROM outbox_events
                WHERE published_at IS NULL
                ORDER BY occurred_at
                LIMIT 50
                FOR UPDATE SKIP LOCKED
                """);
        for (Map<String, Object> row : rows) {
            publishRow(row);
        }
    }

    private void publishRow(Map<String, Object> row) {
        UUID eventId = (UUID) row.get("id");
        try {
            String envelope = toEnvelope(row);
            String key = String.valueOf(row.get("aggregate_id"));
            kafkaTemplate.send(properties.getMessaging().getTopic(), key, envelope).get();
            jdbcTemplate.update(
                    "UPDATE outbox_events SET published_at = now(), last_error = NULL WHERE id = ?",
                    eventId);
        } catch (Exception ex) {
            log.warn("Outbox publish failed for {}", eventId, ex);
            jdbcTemplate.update(
                    """
                    UPDATE outbox_events
                    SET publish_attempts = publish_attempts + 1, last_error = ?
                    WHERE id = ?
                    """,
                    ex.getMessage(),
                    eventId);
        }
    }

    private String toEnvelope(Map<String, Object> row) throws Exception {
        JsonNode payload = objectMapper.readTree(String.valueOf(row.get("payload")));
        String correlationId = textOr(payload, "correlationId", String.valueOf(row.get("id")));
        String causationId = textOr(payload, "causationId", null);
        ObjectNode envelope = objectMapper.createObjectNode();
        envelope.put("eventId", String.valueOf(row.get("id")));
        envelope.put("eventType", String.valueOf(row.get("event_type")));
        envelope.put("schemaVersion", "1.0.0");
        envelope.put("producer", properties.getMessaging().getProducer());
        envelope.put("aggregateType", String.valueOf(row.get("aggregate_type")));
        envelope.put("aggregateId", String.valueOf(row.get("aggregate_id")));
        envelope.put("aggregateVersion", ((Number) row.get("event_version")).intValue());
        envelope.put("occurredAt", toInstant(row.get("occurred_at")).toString());
        envelope.put("correlationId", correlationId);
        if (causationId != null) {
            envelope.put("causationId", causationId);
        }
        envelope.set("payload", payload);
        return objectMapper.writeValueAsString(envelope);
    }

    private static Instant toInstant(Object value) {
        if (value instanceof Timestamp timestamp) {
            return timestamp.toInstant();
        }
        if (value instanceof Instant instant) {
            return instant;
        }
        return Instant.parse(String.valueOf(value));
    }

    private static String textOr(JsonNode payload, String field, String fallback) {
        JsonNode node = payload.get(field);
        if (node == null || node.isNull() || node.asText().isBlank()) {
            return fallback;
        }
        return node.asText();
    }
}
