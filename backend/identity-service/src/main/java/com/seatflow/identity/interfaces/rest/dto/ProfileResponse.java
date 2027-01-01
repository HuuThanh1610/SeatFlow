package com.seatflow.identity.interfaces.rest.dto;

import com.seatflow.identity.domain.model.UserProfile;
import java.util.List;
import java.util.UUID;

public record ProfileResponse(
        UUID id,
        String email,
        String displayName,
        String status,
        List<String> roles) {

    public static ProfileResponse from(UserProfile profile, List<String> roles) {
        return new ProfileResponse(profile.id(), profile.email(), profile.displayName(), profile.status(), roles);
    }
}
