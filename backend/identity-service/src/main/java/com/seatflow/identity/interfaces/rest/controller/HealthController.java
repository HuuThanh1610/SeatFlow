package com.seatflow.identity.interfaces.rest.controller;

import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {

    @GetMapping({"/internal/v1/health", "/api/v1/identity/health"})
    public Map<String, String> health() {
        return Map.of("status", "UP", "service", "identity-service");
    }
}
