## Summary

<!-- What does this PR change and why? -->

## Linked Issue / Story

<!-- e.g., Refs #12 / US-RES-01 -->

## Affected Areas

- [ ] `docs/`
- [ ] `contracts/` (`openapi/` | `asyncapi/`)
- [ ] `backend/` (specify service(s): ``)
- [ ] `frontend/`
- [ ] `infrastructure/`
- [ ] `scripts/` / `.github/workflows/`
- [ ] `tests/`

## Architecture & Reliability Checklist

- [ ] Respects service boundaries (no cross-DB access, no shared domain/JPA entities, no business logic in API Gateway).
- [ ] Domain layer remains free of framework/infrastructure dependencies.
- [ ] OpenAPI / AsyncAPI contracts updated and backward-compatible (or versioned).
- [ ] Flyway migrations (if any) are forward-only and expand/contract-safe.
- [ ] Outbox / Inbox / `Idempotency-Key` rules preserved where applicable.
- [ ] No secrets or credentials committed.

## Verification

<!-- Commands, tests, or screenshots demonstrating the change works -->

## Rollback Notes

<!-- Any special consideration if this change must be reverted -->
