package com.seatflow.identity.application.port.out;

import com.seatflow.identity.domain.model.UserProfile;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserProfileRepository {

    Optional<UserProfile> findById(UUID id);

    List<UserProfile> findAll();

    UserProfile save(UserProfile profile);
}
