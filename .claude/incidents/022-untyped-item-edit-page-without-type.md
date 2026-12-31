# Incident: The edit page of an untyped item came up without its type

**Date**: 2026-12-31
**Severity**: Low
**Status**: Fixed, not deployed yet

## What happened

The Type field was empty when editing an untyped item, and saving failed until it was typed in again. When saving failed, the page also came back without the item's notes.

## Root cause

`FetchPreviewCommand` didn't load the category. It is an optional relation, so reading it unloaded gives `nil` instead of stopping the server, and the page showed an empty field. The page shown after a failed save wasn't given the submitted notes.

## How it was fixed

The fetch command loads the category, and the failed page gets the submitted notes.

## Prevention

- [x] New tests: the edit page has the type, and a failed save keeps the notes

## Tests added

- `tmbr-web/Tests/AppTests/Catalogue/ShallowCatalogueTests.swift`
- `tmbr-web/Tests/E2E/editor-drafts.spec.js`
