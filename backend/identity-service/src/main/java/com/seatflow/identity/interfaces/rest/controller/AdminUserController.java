package com.seatflow.identity.interfaces.rest.controller;

import com.seatflow.identity.application.port.in.ProfileUseCase;
import com.seatflow.identity.domain.model.PlatformRole;
import com.seatflow.identity.interfaces.rest.dto.ProfileResponse;
import com.seatflow.identity.interfaces.rest.dto.ReplaceRolesRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/identity/admin")
@PreAuthorize("hasRole('ADMIN')")
public class AdminUserController {

    private final ProfileUseCase profiles;

    public AdminUserController(ProfileUseCase profiles) {
        this.profiles = profiles;
    }

    @GetMapping("/users")
    public List<ProfileResponse> listUsers() {
        return profiles.listProfiles().stream()
                .map(profile -> ProfileResponse.from(profile, List.of()))
                .toList();
    }

    @PutMapping("/users/{userId}/roles")
    public Set<PlatformRole> replaceRoles(
            @PathVariable UUID userId,
            @Valid @RequestBody ReplaceRolesRequest request) {
        return profiles.replaceRoles(userId, request.roles());
    }
}
