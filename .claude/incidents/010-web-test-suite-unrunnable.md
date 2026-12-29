# Incident: tmbr-web test suite could not run

**Date**: 2026-12-29
**Severity**: High (no backend test had run since #165; an attempt burned ~1 hour)
**Status**: Resolved (infrastructure); 3 old suites still have stale assertions

## What happened

While adding comments, `swift test` couldn't produce a single result. Each fix revealed another failure, and an ad-hoc per-test workaround ran for ~50 minutes without results.

## Root cause

Four independent problems, all hidden because the target never compiled:

1. `Tests/AppTests/AppTests.swift` (the Vapor template's `Todo` tests) referenced types that no longer exist, so the test target didn't build.
2. `xcode-select` pointed at the Command Line Tools, whose swift-testing support is incomplete. VaporTesting failed with "plugin for module 'TestingMacros' not found" (earlier mistaken for a flake).
3. `withApp` called `autoRevert()`, which reverts the **entire** migration history. That fails part-way, leaving `tmbr_test` with migration rows for tables that no longer exist (`quotes`). The history also can't build an empty DB, because modules register in a different order from when the migrations were written.
4. Tests read `DATABASE_NAME`, which the Xcode scheme sets to `tmbr_local`, the dev DB. Combined with (3), running tests from the scheme could wreck local data.

Boot also required S3 and VAPID env vars that tests don't have.

## How it was fixed

- Deleted the template test file.
- `scripts/test.sh` runs `swift test` with Xcode's toolchain when the CLT is selected.
- In `.testing`, the database config uses `TEST_DATABASE_NAME` (default `tmbr_test`) and local defaults.
- `withApp` applies only newer migrations, never reverts, empties data tables (keeping seed tables) before each test, and serializes DB tests with `TestDatabaseLock`.
- `scripts/test-database.sh reset|snapshot` rebuilds `tmbr_test` from a committed schema snapshot (`scripts/test-database.sql`).
- Gallery and Notifications skip their S3 / web-push services in `.testing` when the keys are absent.

Result: the full suite builds incrementally and runs in about 15 s.

## Prevention

- [x] Process/doc change: test commands and DB rules in `tmbr-web/CLAUDE.md`
- [ ] Fix or delete the stale assertions in `SessionTests`, `AlbumTests`, `ShallowCatalogueTests` (role and redirect expectations drifted while the suite couldn't run)
- [ ] Run `scripts/test.sh` in CI so a non-compiling test target can't go unnoticed again
- [ ] Long-term: make the migration list replayable on an empty DB, so the snapshot isn't needed

## Tests added

None in this change; the comments feature (next PR) is the first suite written on the new setup.
