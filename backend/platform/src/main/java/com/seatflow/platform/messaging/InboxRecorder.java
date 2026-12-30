package com.seatflow.platform.messaging;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.seatflow.platform.SeatFlowPlatformProperties;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.transaction.annotation.Transactional;

public class InboxRecorder {

    private static final Logger log = LoggerFactory.getLogger(InboxRecorder.class);

    private final JdbcTemplate jdbcTemplate;
    private final ObjectMapper objectMapper;
    private final SeatFlowPlatformProperties properties;

    public InboxRecorder(
            JdbcTemplate jdbcTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        this.jdbcTemplate = jdbcTemplate;
        this.objectMapper = objectMapper;
        this.properties = properties;
    }

    @KafkaListener(
            topics = "#{'${seatflow.messaging.consume-topics}'.split(',')}",
            groupId = "${spring.application.name}")
    @Transactional
    public void onMessage(String payload) {
        try {
            JsonNode envelope = objectMapper.readTree(payload);
            UUID messageId = UUID.fromString(envelope.path("eventId").asText());
            String eventType = envelope.path("eventType").asText("unknown");
            String consumerName = properties.getMessaging().getConsumerName();
            int inserted = jdbcTemplate.update(
                    """
                    INSERT INTO inbox_messages (consumer_name, message_id, event_type, processed_at)
                    VALUES (?, ?, ?, now())
                    ON CONFLICT (consumer_name, message_id) DO NOTHING
                    """,
                    consumerName,
                    messageId,
                    eventType);
            if (inserted == 0) {
                log.debug("Duplicate inbox message {} for {}", messageId, consumerName);
            }
        } catch (DuplicateKeyException ignored) {
            log.debug("Duplicate inbox message skipped");
        } catch (Exception ex) {
            log.warn("Inbox consume failed: {}", ex.getMessage());
            throw new IllegalStateException("Inbox consume failed", ex);
        }
    }
}
