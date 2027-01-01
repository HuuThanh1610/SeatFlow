# ADR-0013: Keycloak as Identity Provider with OIDC, JWT, and RBAC

- **Status:** Accepted
- **Date:** 2027-01-01
- **Deciders:** SeatFlow Architecture / Engineering

## Context

M1 must deliver registration, login, API authentication, and role checks (PRS FR-01, US-01, US-02). OQ-22 left token format, refresh, and validation location open.

The earlier Identity baseline assumed a custom login API: Identity stores `password_hash`, issues JWT, and keeps `refresh_token_sessions`. That is REST authentication, not OpenID Connect.

SeatFlow needs a standard SPA login, short-lived access tokens, and the same JWT validation on the Gateway and every service. Hand-rolling credential storage, refresh rotation, and session revocation is unnecessary for the MVP.

## Decision

- **Identity Provider:** Keycloak. It owns accounts, passwords, login sessions, refresh tokens, and realm roles.
- **Login protocol:** OIDC Authorization Code + PKCE. The React app redirects to Keycloak. Passwords never go through SeatFlow APIs.
- **Tokens:** Keycloak issues JWT access tokens and ID tokens. Issuer is the SeatFlow realm.
- **User ID:** Keycloak `sub` is the SeatFlow Identity UUID. Other services store that UUID. No cross-database foreign keys.
- **Identity Service:** Business profile only. `users.id` equals `sub`. JIT-provision the profile on the first authenticated call. Identity does not verify passwords or issue tokens.
- **Validation:** API Gateway and every backend service are OAuth2 Resource Servers. Both validate JWT signature, issuer, and expiry via Keycloak JWKS.
- **RBAC:** Realm roles `ATTENDEE`, `ORGANIZER`, `GATE_STAFF`, `ADMIN`. Spring Security maps `realm_access.roles` to `ROLE_*`. Gateway may enforce coarse route roles. Fine-grained ownership stays in the owning service.
- **Organizer and staff scope:** `organizer_memberships` and `event_staff_assignments` stay in Event Service. They are not Keycloak realm roles.
- **Admin role assignment (US-18):** Admin calls Identity. Identity uses the Keycloak Admin API. Changes are authorized and auditable.
- **`identity_db`:** Keep `users`. Drop `password_hash`, `roles`, `user_roles`, and `refresh_token_sessions` in Flyway `V002`. `keycloak_db` is Keycloak's private store, not a SeatFlow bounded context.
- **Local and test login:** A confidential client may use Direct Access Grants for automated tests only. Browser login stays Authorization Code + PKCE.

OQ-22 is resolved by this ADR: Keycloak signs JWT; Gateway and services both validate; refresh stays in Keycloak.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Custom Identity login API issuing JWT | Matches the first `identity_db` draft; fewer moving parts | SeatFlow owns passwords, refresh, revoke, brute-force; not OIDC | Higher security burden for little MVP gain |
| Spring Authorization Server inside Identity | Still OIDC; no extra product | SeatFlow still operates an authorization server | Keycloak already provides realm, login UI, Admin API, JWKS |
| Validate JWT only at the Gateway | Simpler services | A direct call to a service port bypasses auth | Blueprint requires service-side checks as well |

## Consequences

- **Positive:** Standard OIDC/PKCE, no password hashing in SeatFlow, JWKS rotation handled by Keycloak, RBAC claims available to every service.
- **Negative / Trade-offs:** Extra Compose service and realm import; Identity must stay consistent with Keycloak `sub`; local stack needs Keycloak healthy before login tests.
- **Follow-up actions:** Import realm as code; add Keycloak to Compose; protect Gateway and services with Spring Security; implement Identity profile and admin role APIs; keep frontend `keycloak-js` for the frontend milestone, with M1 verifying tokens from Keycloak.
