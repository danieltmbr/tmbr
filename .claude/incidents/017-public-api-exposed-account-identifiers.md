# Incident: Public API exposed the author's email and Apple ID

**Date**: 2026-12-30
**Severity**: High
**Status**: Resolved (v3.0.0)

## What happened

Anyone could read the author's email address and Apple account identifier without signing in, from `GET /api/posts` and from public catalogue and note responses.

## Root cause

`UserResponse` was designed as the signed-in user's own profile, then reused as the embedded `author`/`owner` of public responses. `UserResponse(user:)` copied every account field, so each public DTO that embedded it inherited the email and Apple ID.

## How it was fixed

`email` and `appleID` were removed from `UserResponse`, so no response that embeds it can carry them. Nothing read either value, and no app had been released that required the keys.

## Prevention

- [x] The type itself can't hold account details; a response that needs them has to define its own type
- [x] New test: anonymous post, catalogue item and note responses contain neither the values nor the keys
- [x] Single-post endpoints return `PostResponse`, and database models are no longer `Content`, so a route returning one does not compile

## Tests added

`tmbr-web/Tests/AppTests/Auth/PublicUserDataTests.swift`
