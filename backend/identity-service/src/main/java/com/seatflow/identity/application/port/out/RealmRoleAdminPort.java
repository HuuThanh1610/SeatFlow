package com.seatflow.identity.application.port.out;

import com.seatflow.identity.domain.model.PlatformRole;
import java.util.Set;
import java.util.UUID;

public interface RealmRoleAdminPort {

    Set<PlatformRole> replaceRoles(UUID userId, Set<PlatformRole> roles);
}
