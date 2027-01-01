package com.seatflow.identity.infrastructure.persistence.adapter;

import com.seatflow.identity.application.port.out.UserProfileRepository;
import com.seatflow.identity.domain.model.UserProfile;
import com.seatflow.identity.infrastructure.persistence.entity.UserProfileEntity;
import com.seatflow.identity.infrastructure.persistence.repository.UserProfileJpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

@Component
public class UserProfileRepositoryAdapter implements UserProfileRepository {

    private final UserProfileJpaRepository repository;

    public UserProfileRepositoryAdapter(UserProfileJpaRepository repository) {
        this.repository = repository;
    }

    @Override
    public Optional<UserProfile> findById(UUID id) {
        return repository.findById(id).map(this::toDomain);
    }

    @Override
    public List<UserProfile> findAll() {
        return repository.findAll().stream().map(this::toDomain).toList();
    }

    @Override
    public UserProfile save(UserProfile profile) {
        return toDomain(repository.save(toEntity(profile)));
    }

    private UserProfile toDomain(UserProfileEntity entity) {
        return new UserProfile(
                entity.getId(),
                entity.getEmail(),
                entity.getDisplayName(),
                entity.getStatus(),
                entity.getEmailVerifiedAt(),
                entity.getCreatedAt(),
                entity.getUpdatedAt());
    }

    private UserProfileEntity toEntity(UserProfile profile) {
        UserProfileEntity entity = new UserProfileEntity();
        entity.setId(profile.id());
        entity.setEmail(profile.email());
        entity.setDisplayName(profile.displayName());
        entity.setStatus(profile.status());
        entity.setEmailVerifiedAt(profile.emailVerifiedAt());
        entity.setCreatedAt(profile.createdAt());
        entity.setUpdatedAt(profile.updatedAt());
        return entity;
    }
}
