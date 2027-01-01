package com.seatflow.event.interfaces.rest.controller;

import java.util.Map;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class OrganizerProbeController {

    @GetMapping("/api/v1/events/m1/organizer-probe")
    @PreAuthorize("hasRole('ORGANIZER')")
    public Map<String, String> probe() {
        return Map.of("status", "OK", "role", "ORGANIZER");
    }
}
