# CLAUDE.md — tmbr-web

Vapor 4 backend and Leaf web frontend.

## Stack

Swift 6.0.3 (Swift 5 mode), Vapor 4, Fluent/PostgreSQL, Leaf, Swift Testing

## Commands

Run from the `tmbr-web/` directory:

```bash
swift build
swift run Backend serve
scripts/test.sh                       # all tests (~15 s incremental)
scripts/test.sh --filter SessionTests
scripts/e2e.sh                        # browser tests (Tests/E2E), needs Node and Google Chrome
scripts/test-database.sh reset        # first time / DB in a bad state
```

### Tests
- `scripts/test.sh` uses Xcode's toolchain: with the Command Line Tools selected, VaporTesting fails to build ("TestingMacros plugin not found").
- Tests use `TEST_DATABASE_NAME` (default `tmbr_test`) on a local Postgres — never `DATABASE_NAME` (the Xcode scheme points that at the dev DB). Host/user default to `localhost`/`postgres`.
- The migration history can't build an empty DB, so `tmbr_test` is created from the snapshot `scripts/test-database.sql`. `withTestApp` (never name it `withApp`: VaporTesting has a generic `withApp` that single-expression closures resolve to, booting an unconfigured app) applies only newer migrations, never reverts, and empties all data tables (except seed tables) before each test. Regenerate the snapshot from a migrated DB with `scripts/test-database.sh snapshot` when migrations pile up.
- DB tests are serialized by `TestDatabaseLock`; S3 and web push are skipped in `.testing` when their env vars are absent.

## Constraints (Always Apply)

- Use `request.commandDB`, never `application.db`
- Command Input types are separate from API payloads — map in controllers
- New modules need computed property extensions for dot-syntax (`Commands+X`, `PermissionScopes+X`)
- Response DTOs go in `Routes/API/Responses/`, not `Payloads/`
- HTML/CSS: semantic elements, target tags not classes, flexbox/grid layout
- JS: vanilla only, Controller pattern with `init()`/`destroy()`
- New catalogue types go inside `Catalogue/`, not as top-level modules
- **Shared API models:** when adding a new API response DTO or input payload, add it to `tmbr-core` first as a `Codable & Sendable` type. Add Fluent/Vapor conformances in a separate extension in `tmbr-web`. Check `tmbr-core` before declaring any type the native app may also need.

## Before Starting

Read the relevant doc:
- Database/schema work → `.claude/docs/database.md`
- Module system, commands, permissions, controllers → `.claude/docs/modules.md`
- Frontend (HTML/CSS/JS/Leaf) → `.claude/docs/frontend.md`
- Visual design (spacing, type, placement) → `.claude/docs/design-system.md`
- QA backlog (specific tests to write) → `.claude/docs/qa-backlog.md`
- Monorepo cross-package contracts → `/.claude/docs/repository-layout.md`
- Swift design patterns → `/.claude/docs/swift-patterns.md`
- QA, testing invariants → `/.claude/docs/quality-assurance.md`
