package com.seatflow.ticket.interfaces.rest.controller;

import java.util.Map;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class StaffProbeController {

    @GetMapping("/api/v1/tickets/m1/staff-probe")
    @PreAuthorize("hasRole('GATE_STAFF')")
    public Map<String, String> probe() {
        return Map.of("status", "OK", "role", "GATE_STAFF");
    }
}
