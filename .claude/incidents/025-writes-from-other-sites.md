# Incident: Other sites could write as a signed-in person

**Date**: 2026-12-31
**Severity**: High
**Status**: Resolved in v3.1.0

## What happened

A page on another site could send a form to tmbr.me, and the browser added the visitor's session cookie. If the author had opened such a page while signed in, it could have published a post in their name. It was found in a review; there is no sign that it was used.

## Root cause

- The session cookie was `SameSite=None`, so browsers sent it with requests from any site. Sign-in needed that: Apple's answer comes from Apple's site, and the return path was kept in the session.
- The editor forms checked a `_csrf` token, but each handler had to do that itself. The API, image upload, untyped items and notes didn't. `PostPayload` even has the field, and the API ignored it.

## How it was fixed

- `SameOriginMiddleware` rejects signed-in writes that don't come from this site. It uses `Sec-Fetch-Site`, or `Origin` in older browsers, and covers every route.
- The session cookie is `SameSite=Lax`. Sign-in no longer needs the session (see 026).
- Requests with an `Authorization` header pass, because browsers never add one by themselves.

## Prevention

- [x] New tests: writes from other sites, from this site, and without any of the headers
- [x] The check is in one place, so a new route can't forget it
- [x] Rule in `modules.md`

## Tests added

`tmbr-web/Tests/AppTests/Auth/SameOriginTests.swift`
