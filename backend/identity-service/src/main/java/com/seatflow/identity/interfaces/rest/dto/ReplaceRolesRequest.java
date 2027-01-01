package com.seatflow.identity.interfaces.rest.dto;

import com.seatflow.identity.domain.model.PlatformRole;
import jakarta.validation.constraints.NotEmpty;
import java.util.Set;

public record ReplaceRolesRequest(@NotEmpty Set<PlatformRole> roles) {
}
