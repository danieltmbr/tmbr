# Incident: Sign-in could send people to another site

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Resolved

## What happened

A link such as `/signin?redirectReturn=https://example.com` opened the real sign-in page, and sent people to the other site right after they signed in. Someone could have used it to make a fake page look like part of this site. It was found in a review; there is no sign that it was used.

## Root cause

`Page.signIn` stored the `redirectReturn` query value in the session as it was, and `AuthWebController.signIn` redirected to it. The comment forms already checked their return path, but with a private helper in `CommentsWebController`, so sign-in didn't have it.

## How it was fixed

The check is now `String.localPath` in `web-core`. Sign-in uses it when it reads the value and again when it redirects, and falls back to `/`. It also rejects control characters, which browsers drop before they read an address. `catalogue-editor.js` sent a full address and now sends a path.

## Prevention

- [x] New test: paths on this site are kept, other addresses end at `/`
- [x] One shared check: every redirect target that comes from a request goes through `localPath`

## Tests added

`tmbr-web/Tests/AppTests/Auth/SignInReturnTests.swift`
