package com.seatflow.platform.idempotency;

import com.seatflow.platform.SeatFlowPlatformProperties;
import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@ConditionalOnProperty(prefix = "seatflow.idempotency", name = "enabled", havingValue = "true")
public class IdempotencyProbeController {

    private final SeatFlowPlatformProperties properties;

    public IdempotencyProbeController(SeatFlowPlatformProperties properties) {
        this.properties = properties;
    }

    @PostMapping("${seatflow.idempotency.probe-path}")
    public Map<String, Object> probe(@RequestBody(required = false) Map<String, Object> body, HttpServletRequest request) {
        return Map.of(
                "status", "RECORDED",
                "path", request.getRequestURI(),
                "probePath", properties.getIdempotency().getProbePath(),
                "echo", body == null ? Map.of() : body);
    }
}
