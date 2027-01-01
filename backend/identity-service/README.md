# identity-service

Owns `identity_db` user profiles. Keycloak is the Identity Provider ([ADR-0013](../../docs/architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md)). Flyway `V001` is the original baseline; `V002` drops password, local roles, and refresh sessions. `users.id` equals Keycloak `sub`.
