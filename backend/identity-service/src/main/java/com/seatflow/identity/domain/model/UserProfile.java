package com.seatflow.identity.domain.model;

import com.seatflow.identity.domain.exception.InvalidProfileException;
import java.time.Instant;
import java.util.UUID;

public class UserProfile {

    private final UUID id;
    private final String email;
    private String displayName;
    private final String status;
    private final Instant emailVerifiedAt;
    private final Instant createdAt;
    private Instant updatedAt;

    public UserProfile(
            UUID id,
            String email,
            String displayName,
            String status,
            Instant emailVerifiedAt,
            Instant createdAt,
            Instant updatedAt) {
        this.id = id;
        this.email = email;
        this.displayName = displayName;
        this.status = status;
        this.emailVerifiedAt = emailVerifiedAt;
        this.createdAt = createdAt;
        this.updatedAt = updatedAt;
    }

    public static UserProfile provision(UUID id, String email, String displayName, boolean emailVerified) {
        if (id == null) {
            throw new InvalidProfileException("User id is required");
        }
        if (email == null || email.isBlank()) {
            throw new InvalidProfileException("Email is required");
        }
        String name = (displayName == null || displayName.isBlank()) ? email : displayName.trim();
        Instant now = Instant.now();
        return new UserProfile(
                id,
                email.trim().toLowerCase(),
                name,
                "ACTIVE",
                emailVerified ? now : null,
                now,
                now);
    }

    public void rename(String displayName) {
        if (displayName == null || displayName.isBlank()) {
            throw new InvalidProfileException("Display name is required");
        }
        this.displayName = displayName.trim();
        this.updatedAt = Instant.now();
    }

    public UUID id() {
        return id;
    }

    public String email() {
        return email;
    }

    public String displayName() {
        return displayName;
    }

    public String status() {
        return status;
    }

    public Instant emailVerifiedAt() {
        return emailVerifiedAt;
    }

    public Instant createdAt() {
        return createdAt;
    }

    public Instant updatedAt() {
        return updatedAt;
    }
}
