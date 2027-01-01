package com.seatflow.platform;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "seatflow")
public class SeatFlowPlatformProperties {

    private final Messaging messaging = new Messaging();
    private final Idempotency idempotency = new Idempotency();
    private final Security security = new Security();

    public Messaging getMessaging() {
        return messaging;
    }

    public Idempotency getIdempotency() {
        return idempotency;
    }

    public Security getSecurity() {
        return security;
    }

    public static class Messaging {
        private boolean enabled = false;
        private String topic;
        private String producer;
        private String consumeTopics = "";
        private String consumerName;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }

        public String getTopic() {
            return topic;
        }

        public void setTopic(String topic) {
            this.topic = topic;
        }

        public String getProducer() {
            return producer;
        }

        public void setProducer(String producer) {
            this.producer = producer;
        }

        public String getConsumeTopics() {
            return consumeTopics;
        }

        public void setConsumeTopics(String consumeTopics) {
            this.consumeTopics = consumeTopics;
        }

        public String getConsumerName() {
            return consumerName;
        }

        public void setConsumerName(String consumerName) {
            this.consumerName = consumerName;
        }
    }

    public static class Idempotency {
        private boolean enabled = false;
        private String table;
        private String probePath;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }

        public String getTable() {
            return table;
        }

        public void setTable(String table) {
            this.table = table;
        }

        public String getProbePath() {
            return probePath;
        }

        public void setProbePath(String probePath) {
            this.probePath = probePath;
        }
    }

    public static class Security {
        private boolean enabled = true;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }
    }
}
