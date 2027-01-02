# Incident: Every restart signed everybody out, and a second editor broke the first

**Date**: 2027-01-02
**Severity**: Medium
**Status**: Fixed, not deployed yet

## What happened

- Everybody had to sign in again after every deploy and after Heroku's daily restart, also in the middle of writing.
- Saving failed with "Invalid form token. Please reload the editor and try again." when another editor had been opened in the meantime. The same happened to the "Sync tracklist" button when another playlist had been opened.

## Root cause

- Sessions were kept in the server's memory (`app.sessions.use(.memory)`), and the cookie ended with the browser session.
- All editors kept their form token under one session key, so opening an editor replaced the token of the one before.

## How it was fixed

- Sessions are in the database, for 30 days after they were last used.
- The editors and the playlist page have no form token any more. `SameOriginMiddleware` already rejects writes that another site makes.
- The comments section only uses the session of signed-in people, so visitors and bots don't add rows.

## Prevention

- [x] New tests: a session survives a restart and expires, visitors leave no rows, and an editor can save after another one was opened
- [x] Doc change: `tmbr-web/.claude/docs/modules.md`, "Requests In and Out"

## Tests added

- `tmbr-web/Tests/AppTests/Auth/SessionTests.swift`
