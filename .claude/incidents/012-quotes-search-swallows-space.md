# Incident: Space couldn't be typed in the quotes search

**Date**: 2026-12-30
**Severity**: Low
**Status**: Resolved

## What happened

In the focused layout of `/quotes`, pressing space in the search field moved to the next quote instead of typing a space, so searching for more than one word was impossible. The arrow and Page Up/Down keys were caught the same way. The list layout was not affected.

## Root cause

`QuoteFocusController` listens for `keydown` on `document` and calls `preventDefault()` for space, arrows and Page Up/Down. It never checked where the key press came from, so it also handled keys typed into the search field.

## How it was fixed

`onKeyDown` in `quote-focus.js` ignores events whose target is inside an `input` or `textarea`. This also lets space toggle the filter checkboxes.

## Prevention

- [ ] New test: in the focused layout, typing "a b" in the search field gives "a b", and space outside the field still moves to the next quote. Blocked on the Playwright E2E setup (see `tmbr-web/.claude/docs/qa-backlog.md`).
- [x] Process: a `keydown` listener on `document` or `window` that calls `preventDefault()` must ignore events from text fields.

## Tests added

None: there is no JavaScript test setup yet. Checked by hand with a one-off Playwright script.
