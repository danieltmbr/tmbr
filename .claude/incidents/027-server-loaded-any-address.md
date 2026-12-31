# Incident: The server loaded any address it was given

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Resolved in v3.1.0

## What happened

Anyone who was signed in could make the server load any address, through the link lookup of the catalogue and the image import. That included addresses only the server can reach. Little came back, but the error messages contained the status code, which tells whether something is there. It was found in a review; there is no sign that it was used.

## Root cause

- Both commands passed the address to `request.client`, which loads anything and follows redirects.
- Both only asked for a signed-in user, like the gallery in 024.

## How it was fixed

- `request.publicWebClient` only loads public addresses, on the standard ports. It checks every redirect, and connects to the exact IP address it checked, so a name can't point somewhere else a moment later. It also limits time and size.
- Failures all give the same message. The log has the details.
- Looking up a link needs the author or admin role.

While building it, every test passed but every real link failed: the new client returned a body that didn't start at index 0, and the commands assumed it did. The tests used made-up answers. Loading real pages showed it before the release.

## Prevention

- [x] New tests: private addresses in many spellings, redirects, and a real connection to a local server
- [x] Rule in `modules.md`: addresses from people go through `publicWebClient`
- [x] Lesson: when replacing a network client, try it against real sites once

## Tests added

`tmbr-web/Tests/AppTests/Web/PublicWebClientTests.swift`
