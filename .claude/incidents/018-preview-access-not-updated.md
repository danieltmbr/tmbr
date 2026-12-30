# Incident: Items switched to private stayed visible in the catalogue

**Date**: 2026-12-30
**Severity**: High
**Status**: Resolved (v3.0.0)

## What happened

After switching a public catalogue item to private, its title still showed in `/catalogue` and `/catalogue/item/:id` still opened for anyone. Tracks imported with an album or playlist stayed public too. The item's own page and its notes were hidden correctly.

## Root cause

`Preview.parentAccess` is a copy of the item's access, and the catalogue filters by it. `PreviewModelMiddleware` set it on create and adoption, but not on update.

## How it was fixed

The middleware's `update` now mirrors the item's access to its preview and to the unpromoted tracks of an album or playlist. The `SyncPreviewAccess` migration repairs existing rows, including notes left public under a private item.

## Prevention

- [x] New tests: access follows the item for all six item types, through the editor, and for tracks
- [ ] Long-term fix: consider filtering by the item's access directly instead of a copy

## Tests added

`tmbr-web/Tests/AppTests/Catalogue/ItemAccessTests.swift`
