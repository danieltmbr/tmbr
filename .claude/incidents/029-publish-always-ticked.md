# Incident: Publish was always ticked in the post editor

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Fixed, not deployed yet

## What happened

Publish was ticked whenever the post editor opened, also for a new post and for a saved draft. Saving a draft published it unless the author unticked the box first.

## Root cause

The template had `#if(state=="published"){ checked }`. Leaf needs `#if(…):…#endif`; it wrote out the braces and `checked` as plain text, so the checkbox had the `checked` attribute whatever the state was. Leaf doesn't report this as an error.

## How it was fixed

The condition uses Leaf's syntax. No other template had the same mistake.

## Prevention

- [x] New tests: Publish is ticked only for a published post, and a new post is saved as a draft unless it is ticked

## Tests added

- `tmbr-web/Tests/AppTests/Posts/PostEditorTests.swift`
- `tmbr-web/Tests/E2E/editor-drafts.spec.js`
