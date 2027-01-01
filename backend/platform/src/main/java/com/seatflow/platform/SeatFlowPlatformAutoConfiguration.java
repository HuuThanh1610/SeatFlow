package com.seatflow.platform;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.seatflow.platform.correlation.CorrelationIdFilter;
import com.seatflow.platform.idempotency.IdempotencyFilter;
import com.seatflow.platform.idempotency.IdempotencyProbeController;
import com.seatflow.platform.messaging.InboxRecorder;
import com.seatflow.platform.messaging.OutboxPublisher;
import javax.sql.DataSource;
import com.seatflow.platform.security.ServletSecurityConfiguration;
import org.springframework.boot.autoconfigure.AutoConfiguration;
import org.springframework.context.annotation.Import;
import org.springframework.boot.autoconfigure.condition.ConditionalOnBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.boot.autoconfigure.jdbc.DataSourceAutoConfiguration;
import org.springframework.boot.autoconfigure.kafka.KafkaAutoConfiguration;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.web.servlet.FilterRegistrationBean;
import org.springframework.context.annotation.Bean;
import org.springframework.core.Ordered;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.annotation.EnableKafka;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.scheduling.annotation.EnableScheduling;

@AutoConfiguration(after = {DataSourceAutoConfiguration.class, KafkaAutoConfiguration.class})
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
@EnableConfigurationProperties(SeatFlowPlatformProperties.class)
@Import(ServletSecurityConfiguration.class)
@EnableScheduling
@EnableKafka
public class SeatFlowPlatformAutoConfiguration {

    @Bean
    FilterRegistrationBean<CorrelationIdFilter> seatFlowCorrelationIdFilter() {
        FilterRegistrationBean<CorrelationIdFilter> registration = new FilterRegistrationBean<>();
        registration.setFilter(new CorrelationIdFilter());
        registration.setOrder(Ordered.HIGHEST_PRECEDENCE);
        return registration;
    }

    @Bean
    @ConditionalOnProperty(prefix = "seatflow.messaging", name = "enabled", havingValue = "true")
    @ConditionalOnBean({DataSource.class, KafkaTemplate.class})
    OutboxPublisher outboxPublisher(
            JdbcTemplate jdbcTemplate,
            KafkaTemplate<String, String> kafkaTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        return new OutboxPublisher(jdbcTemplate, kafkaTemplate, objectMapper, properties);
    }

    @Bean
    @ConditionalOnProperty(prefix = "seatflow.messaging", name = "enabled", havingValue = "true")
    @ConditionalOnBean(DataSource.class)
    InboxRecorder inboxRecorder(
            JdbcTemplate jdbcTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        return new InboxRecorder(jdbcTemplate, objectMapper, properties);
    }

    @Bean
    @ConditionalOnProperty(prefix = "seatflow.idempotency", name = "enabled", havingValue = "true")
    @ConditionalOnBean(DataSource.class)
    FilterRegistrationBean<IdempotencyFilter> idempotencyFilter(
            JdbcTemplate jdbcTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        FilterRegistrationBean<IdempotencyFilter> registration = new FilterRegistrationBean<>();
        registration.setFilter(new IdempotencyFilter(jdbcTemplate, objectMapper, properties));
        registration.setOrder(Ordered.HIGHEST_PRECEDENCE + 20);
        return registration;
    }

    @Bean
    @ConditionalOnProperty(prefix = "seatflow.idempotency", name = "enabled", havingValue = "true")
    IdempotencyProbeController idempotencyProbeController(SeatFlowPlatformProperties properties) {
        return new IdempotencyProbeController(properties);
    }
}
