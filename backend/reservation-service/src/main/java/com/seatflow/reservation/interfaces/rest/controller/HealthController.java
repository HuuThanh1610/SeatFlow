package com.seatflow.reservation.interfaces.rest.controller;

import java.util.Map;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {

    @GetMapping({"/internal/v1/health", "/api/v1/reservations/health"})
    public Map<String, String> health() {
        return Map.of("status", "UP", "service", "reservation-service");
    }
}
