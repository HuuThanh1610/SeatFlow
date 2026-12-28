# ADR-0002: Backend Build System and Java Runtime Stack

- **Status:** Accepted
- **Date:** 2026-12-25
- **Deciders:** SeatFlow Architecture / Engineering

## Context

All 7 domain microservices and the `api-gateway` under `backend/` require a standardized build tool, Java LTS version, and Spring ecosystem baseline so each service builds reproducibly in local development, Docker multi-stage builds, and GitHub Actions CI.

## Decision

- **Java Runtime:** **Java 21 LTS** (Eclipse Temurin JRE/JDK in containers).
- **Framework Baseline:** **Spring Boot 3.4.x** with **Spring Cloud 2024.0.x** (for `api-gateway`).
- **Build Tool:** **Apache Maven** (with Maven Wrapper `mvnw` so contributors and CI use a pinned Maven version).
- **Service Independence:** Each service under `backend/<service>/` maintains its own `pom.xml` and builds independently in CI (`backend-ci.yml`, `integration-tests.yml`, `docker-build.yml`) with zero compile-time dependencies on sibling services.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Gradle (Kotlin DSL) + Java 21 | Concise DSL, build cache | Steeper DSL maintenance when keeping services standalone | Maven XML is explicit, conventional for enterprise Java portfolios, and straightforward in Docker layer caching |
| Maven + Java 17 LTS | Mature LTS | Misses Java 21 language features (record patterns, pattern matching `switch`, virtual threads option) | Java 21 is the current mainstream enterprise LTS |

## Consequences

- **Positive:** Uniform build lifecycle (`./mvnw verify`), predictable dependency resolution, first-class support in Dependabot, Trivy, and Spring Boot layered JAR Dockerfiles.
- **Negative / Trade-offs:** Verbose `pom.xml` files across 8 backend directories; mitigated by keeping dependencies minimal per service.
- **Follow-up actions:** Configure Eclipse Temurin 21 in `infrastructure/docker/dockerfiles/` and `.github/workflows/backend-ci.yml`.
