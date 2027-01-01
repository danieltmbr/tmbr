# Incident: Saving an item copied its image, and removing the image did nothing

**Date**: 2027-01-02
**Severity**: Low
**Status**: Fixed, not deployed yet

## What happened

For items without a type of their own (recipes, links and so on):

- Saving a change made the server download the item's thumbnail from the site itself and add it to the gallery as a new image, which the item then used.
- Removing the image in the editor and saving had no effect.

## Root cause

- The editor put the address of the stored thumbnail in `artwork-source-url`, which is for images on other sites, and left `artwork-id` empty.
- `UpdatePreviewItemCommand` only changed the image when it got an ID, so "no image" meant "keep the old one".

## How it was fixed

The editor submits the ID of the stored image, and the command sets whatever image it gets, including none.

Copies made before the fix are still in the gallery.

## Prevention

- [x] New tests: saving an item again keeps the same image and adds none to the gallery, and an image can be removed
- [x] Doc change: `tmbr-web/.claude/docs/modules.md` says what `artwork-source-url` is for

## Tests added

- `tmbr-web/Tests/AppTests/Gallery/ImagePathTests.swift`
- `tmbr-web/Tests/E2E/editor-drafts.spec.js`
