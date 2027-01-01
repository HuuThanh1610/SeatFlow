package com.seatflow.identity.application.port.in;

import com.seatflow.identity.domain.model.PlatformRole;
import com.seatflow.identity.domain.model.UserProfile;
import java.util.List;
import java.util.Set;
import java.util.UUID;

public interface ProfileUseCase {

    UserProfile getOrProvision(UUID userId, String email, String displayName, boolean emailVerified);

    UserProfile updateDisplayName(UUID userId, String displayName);

    List<UserProfile> listProfiles();

    Set<PlatformRole> replaceRoles(UUID userId, Set<PlatformRole> roles);
}
