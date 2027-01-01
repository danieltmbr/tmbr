# Incident: A package update didn't compile on Linux

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Resolved in v3.2.0

## What happened

All tests passed on a Mac and the update in #266 was merged, but Heroku couldn't compile it. Heroku kept v3.1.0 running, so the site stayed up. Until it was fixed, `main` couldn't be deployed and the fix in 030 wasn't live.

## Root cause

`swift-webpush` uses `replacingOccurrences`, `localizedDescription` and `formatted(date:time:)` in three files. They are part of `Foundation`, but on Linux those files only import the smaller `FoundationEssentials`.

It compiled anyway, because `swift-crypto` 3 imports `Foundation` and Swift made it visible to `swift-webpush` too. `swift-crypto` 4 imports `FoundationEssentials`, so the missing import became an error.

On a Mac the library always imports `Foundation`, so neither Xcode nor the tests could show it. Nothing compiled the server on Linux before a deploy.

## How it was fixed

`swift-webpush` comes from a fork, `danieltmbr/swift-webpush` at `0.4.2-tmbr.1`, which imports `Foundation` in those files.

## Prevention

- [x] GitHub compiles the server on Linux for every pull request that changes it or its packages (`.github/workflows/linux-build.yml`)
- [x] The deploy checklist asks for that check
- [ ] Long-term fix: offer the change to `mochidev/swift-webpush`, and go back to the original once it is released

## Tests added

None. The Linux build is the check.
