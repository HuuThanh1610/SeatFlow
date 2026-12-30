package com.seatflow.platform.idempotency;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.seatflow.platform.SeatFlowPlatformProperties;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.core.Ordered;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.filter.OncePerRequestFilter;
import org.springframework.web.util.ContentCachingResponseWrapper;

public class IdempotencyFilter extends OncePerRequestFilter implements Ordered {

    public static final String HEADER = "Idempotency-Key";
    public static final String CALLER_HEADER = "X-Caller-Id";

    private static final Set<String> MUTATING = Set.of("POST", "PUT", "PATCH", "DELETE");

    private final JdbcTemplate jdbcTemplate;
    private final ObjectMapper objectMapper;
    private final SeatFlowPlatformProperties properties;

    public IdempotencyFilter(
            JdbcTemplate jdbcTemplate,
            ObjectMapper objectMapper,
            SeatFlowPlatformProperties properties) {
        this.jdbcTemplate = jdbcTemplate;
        this.objectMapper = objectMapper;
        this.properties = properties;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        if (!MUTATING.contains(request.getMethod())) {
            return true;
        }
        String path = request.getRequestURI();
        return path.startsWith("/actuator") || path.equals("/internal/v1/health");
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {
        String key = request.getHeader(HEADER);
        if (key == null || key.isBlank()) {
            writeJson(response, 400, Map.of("code", "IDEMPOTENCY_KEY_REQUIRED"));
            return;
        }
        CachedBodyHttpServletRequest cachedRequest = new CachedBodyHttpServletRequest(request);
        String callerId = headerOr(cachedRequest, CALLER_HEADER, "anonymous");
        String scope = cachedRequest.getMethod() + " " + cachedRequest.getRequestURI();
        String hash = sha256(cachedRequest.getCachedBody());
        String table = requireTable(properties.getIdempotency().getTable());

        try {
            jdbcTemplate.update(
                    """
                    INSERT INTO %s (caller_id, command_scope, idempotency_key, request_hash)
                    VALUES (?, ?, ?, ?)
                    """.formatted(table),
                    callerId,
                    scope,
                    key,
                    hash);
        } catch (DataIntegrityViolationException ex) {
            replayOrReject(response, table, callerId, scope, key, hash);
            return;
        }

        ContentCachingResponseWrapper cachedResponse = new ContentCachingResponseWrapper(response);
        filterChain.doFilter(cachedRequest, cachedResponse);
        byte[] body = cachedResponse.getContentAsByteArray();
        jdbcTemplate.update(
                """
                UPDATE %s
                SET response_status = ?, response_body = CAST(? AS jsonb)
                WHERE caller_id = ? AND command_scope = ? AND idempotency_key = ?
                """.formatted(table),
                cachedResponse.getStatus(),
                toJsonBody(body),
                callerId,
                scope,
                key);
        cachedResponse.copyBodyToResponse();
    }

    private void replayOrReject(
            HttpServletResponse response,
            String table,
            String callerId,
            String scope,
            String key,
            String hash) throws IOException {
        List<Map<String, Object>> rows = jdbcTemplate.queryForList(
                """
                SELECT request_hash, response_status, response_body
                FROM %s
                WHERE caller_id = ? AND command_scope = ? AND idempotency_key = ?
                """.formatted(table),
                callerId,
                scope,
                key);
        if (rows.isEmpty()) {
            writeJson(response, 409, Map.of("code", "IDEMPOTENCY_IN_PROGRESS"));
            return;
        }
        Map<String, Object> row = rows.getFirst();
        if (!hash.equals(String.valueOf(row.get("request_hash")).trim())) {
            writeJson(response, 409, Map.of("code", "IDEMPOTENCY_KEY_REUSED"));
            return;
        }
        Object status = row.get("response_status");
        if (status == null) {
            writeJson(response, 409, Map.of("code", "IDEMPOTENCY_IN_PROGRESS"));
            return;
        }
        response.setStatus(((Number) status).intValue());
        Object body = row.get("response_body");
        if (body != null) {
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            response.getOutputStream().write(String.valueOf(body).getBytes(StandardCharsets.UTF_8));
        }
    }

    private String toJsonBody(byte[] body) throws IOException {
        if (body.length == 0) {
            return "null";
        }
        String raw = new String(body, StandardCharsets.UTF_8);
        try {
            objectMapper.readTree(raw);
            return raw;
        } catch (Exception ex) {
            return objectMapper.writeValueAsString(raw);
        }
    }

    private static String requireTable(String table) {
        return switch (table) {
            case "reservation_idempotency", "order_idempotency", "payment_idempotency", "ticket_idempotency" -> table;
            default -> throw new IllegalStateException("Unsupported idempotency table: " + table);
        };
    }

    private void writeJson(HttpServletResponse response, int status, Map<String, String> body) throws IOException {
        response.setStatus(status);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        objectMapper.writeValue(response.getOutputStream(), body);
    }

    private static String headerOr(HttpServletRequest request, String name, String fallback) {
        String value = request.getHeader(name);
        return value == null || value.isBlank() ? fallback : value;
    }

    private static String sha256(byte[] body) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(body));
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    @Override
    public int getOrder() {
        return Ordered.HIGHEST_PRECEDENCE + 20;
    }
}
