# Incident: Catalogue previews had no cover image

**Date**: 2026-12-30
**Severity**: Low
**Status**: Resolved

## What happened

Every item with a cover had an empty `Preview.image`. The website doesn't show it, but the API returns it and the native app uses it.

## Root cause

The preview middleware copied `item.cover?.id`. `cover` is `nil` unless the relation is loaded, which it isn't when an item is saved, so each save stored "no image" without an error.

## How it was fixed

Copy `item.$cover.id`, which is always available. The `SyncPreviewImages` migration fills in existing rows.

## Prevention

- [x] New tests: the image follows the cover on create, change and removal, for all six item types
- [x] Rule: to copy a relation's id, read `$relation.id`, never `relation?.id`

## Tests added

`tmbr-web/Tests/AppTests/Catalogue/PreviewImageTests.swift`
