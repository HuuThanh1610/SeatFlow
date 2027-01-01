package com.seatflow.identity.application.service;

import com.seatflow.identity.application.port.in.ProfileUseCase;
import com.seatflow.identity.application.port.out.RealmRoleAdminPort;
import com.seatflow.identity.application.port.out.UserProfileRepository;
import com.seatflow.identity.domain.exception.InvalidProfileException;
import com.seatflow.identity.domain.model.PlatformRole;
import com.seatflow.identity.domain.model.UserProfile;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProfileService implements ProfileUseCase {

    private final UserProfileRepository profiles;
    private final RealmRoleAdminPort realmRoles;

    public ProfileService(UserProfileRepository profiles, RealmRoleAdminPort realmRoles) {
        this.profiles = profiles;
        this.realmRoles = realmRoles;
    }

    @Override
    @Transactional
    public UserProfile getOrProvision(UUID userId, String email, String displayName, boolean emailVerified) {
        return profiles.findById(userId)
                .orElseGet(() -> profiles.save(UserProfile.provision(userId, email, displayName, emailVerified)));
    }

    @Override
    @Transactional
    public UserProfile updateDisplayName(UUID userId, String displayName) {
        UserProfile profile = profiles.findById(userId)
                .orElseThrow(() -> new InvalidProfileException("Profile not found"));
        profile.rename(displayName);
        return profiles.save(profile);
    }

    @Override
    @Transactional(readOnly = true)
    public List<UserProfile> listProfiles() {
        return profiles.findAll();
    }

    @Override
    public Set<PlatformRole> replaceRoles(UUID userId, Set<PlatformRole> roles) {
        if (roles == null || roles.isEmpty()) {
            throw new InvalidProfileException("At least one platform role is required");
        }
        return realmRoles.replaceRoles(userId, roles);
    }
}
