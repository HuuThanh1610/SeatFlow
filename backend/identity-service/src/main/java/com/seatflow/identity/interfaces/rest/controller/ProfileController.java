package com.seatflow.identity.interfaces.rest.controller;

import com.seatflow.identity.application.port.in.ProfileUseCase;
import com.seatflow.identity.domain.model.UserProfile;
import com.seatflow.identity.interfaces.rest.dto.ProfileResponse;
import com.seatflow.identity.interfaces.rest.dto.UpdateProfileRequest;
import com.seatflow.platform.security.RealmRoleConverter;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/identity")
public class ProfileController {

    private final ProfileUseCase profiles;

    public ProfileController(ProfileUseCase profiles) {
        this.profiles = profiles;
    }

    @GetMapping("/me")
    public ProfileResponse me(@AuthenticationPrincipal Jwt jwt) {
        UserProfile profile = profiles.getOrProvision(
                UUID.fromString(jwt.getSubject()),
                jwt.getClaimAsString("email"),
                displayName(jwt),
                Boolean.TRUE.equals(jwt.getClaim("email_verified")));
        return ProfileResponse.from(profile, platformRoles(jwt));
    }

    @PatchMapping("/me")
    public ProfileResponse updateMe(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody UpdateProfileRequest request) {
        UUID userId = UUID.fromString(jwt.getSubject());
        profiles.getOrProvision(
                userId,
                jwt.getClaimAsString("email"),
                displayName(jwt),
                Boolean.TRUE.equals(jwt.getClaim("email_verified")));
        UserProfile profile = profiles.updateDisplayName(userId, request.displayName());
        return ProfileResponse.from(profile, platformRoles(jwt));
    }

    private static String displayName(Jwt jwt) {
        String name = jwt.getClaimAsString("name");
        if (name != null && !name.isBlank()) {
            return name;
        }
        return jwt.getClaimAsString("preferred_username");
    }

    @SuppressWarnings("unchecked")
    private static List<String> platformRoles(Jwt jwt) {
        Object realmAccess = jwt.getClaim("realm_access");
        if (!(realmAccess instanceof java.util.Map<?, ?> access)) {
            return List.of();
        }
        Object roles = access.get("roles");
        if (!(roles instanceof java.util.Collection<?> values)) {
            return List.of();
        }
        return values.stream()
                .map(String::valueOf)
                .filter(RealmRoleConverter.PLATFORM_ROLES::contains)
                .sorted()
                .toList();
    }
}
