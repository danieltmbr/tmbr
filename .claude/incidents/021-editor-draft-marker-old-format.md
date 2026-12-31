# Incident: The editor still held the last post after saving it

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Fixed, not deployed yet. Follow-up to 004, which had the wrong root cause

## What happened

On production, opening the editor after saving a post or an untyped item showed the saved content again, every time. It always worked on localhost, and earlier fixes changed nothing.

## Root cause

On submit, `markPendingClear` adds the draft's key to `editor:pendingClear` in localStorage, and `clearIfPending` clears the draft when the editor next opens. Until May 2026 that marker was a plain string (`editor:post:new`), afterwards a JSON list.

A browser that still had a plain string made `JSON.parse` throw in both methods. Both caught the error and ignored it, so nothing was marked, nothing was cleared, and the old value was never replaced. That browser stayed broken for good. A browser without the old value never had the problem, which is why it couldn't be reproduced locally.

This is reproduced with the old scripts in a browser test. The value in the affected browser itself wasn't inspected.

The back/forward cache, blamed in 004, can't explain it: opening the editor from a link always runs its scripts.

Songs, albums, playlists, books, movies and podcasts got a second mechanism in #223 (`?clearDraft=` on the redirect after saving) and weren't affected since. Posts and untyped items never got it.

## How it was fixed

- An unreadable marker counts as empty, so the next save replaces it
- Posts and untyped items also clear their draft through `?clearDraft=`

## Prevention

- [x] Browser tests with a clean browser and with both old markers, for four editors
- [x] Rule in `quality-assurance.md`: data in localStorage outlives a deploy

## Tests added

`tmbr-web/Tests/E2E/editor-drafts.spec.js`, run with `tmbr-web/scripts/e2e.sh`
