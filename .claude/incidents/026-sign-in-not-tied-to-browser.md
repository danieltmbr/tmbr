# Incident: A sign-in could be finished in another browser

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Resolved in v3.1.0

## What happened

Someone could start signing in with their own account, and get another person's browser to finish it. That person would then have used the site in the wrong account without noticing. It was found in a review; there is no sign that it was used.

## Root cause

The `state` sent to Apple was signed and expired after five minutes, but nothing tied it to a browser. It proved that this site had started a sign-in, not that this browser had. The nonce was only compared when Apple's token had one, so a token without it was accepted.

## How it was fixed

- `/signin` puts the nonce in a cookie that lasts five minutes and is only sent to `/apple/auth`. The callback compares it with the `state` before anything else.
- A token without a nonce is rejected.
- The return path is in the signed `state` instead of the session.
- A failed check answers 403 with an explanation. A 401 would have led back to the sign-in page without saying why.

With two sign-in pages open, only the one opened last works.

## Prevention

- [x] New tests: no cookie, another browser's cookie, a forged state, and a missing nonce
- [x] Checked by hand after the deploy: Apple's token can't be made in a test, so a complete sign-in isn't covered

## Tests added

`tmbr-web/Tests/AppTests/Auth/SignInCallbackTests.swift`
