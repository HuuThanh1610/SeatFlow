package com.seatflow.identity.infrastructure.persistence.repository;

import com.seatflow.identity.infrastructure.persistence.entity.UserProfileEntity;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserProfileJpaRepository extends JpaRepository<UserProfileEntity, UUID> {
}
