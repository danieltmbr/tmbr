# Incident: Any signed-in person could add images and see the whole gallery

**Date**: 2026-12-31
**Severity**: High
**Status**: Resolved in v3.1.0

## What happened

Anyone with an Apple Account could sign in, upload images, and list every image in the gallery, including those meant for drafts and private items. They could also upload an SVG with a script in it. Opened directly, that script would have run on tmbr.me as the person who opened it.

It was found in a review. Production had no SVG in the gallery when this was fixed, so there is no sign that it was used that way.

## Root cause

- The gallery's permissions were `AuthPermission<Void>()`, which only asks for a signed-in user. Readers can have an account too, so that was almost anyone.
- The type of an uploaded file was taken from what the sender declared.
- Files were served without headers that limit what they can do in a browser.

This is the same cause as 020: a check for "signed in" where "author" was meant.

## How it was fixed

- Adding, listing and looking up images need the author or admin role. Authors see their own images, admins see all.
- `MediaContentType(data:)` reads the type from the content.
- `/gallery/data/:key` sends `nosniff` and a `Content-Security-Policy` with `sandbox`. SVGs are still allowed, so these headers are what stops their scripts.
- Cloudflare's copies were purged, because images are cached for a year with their old headers.

Image files stay public for anyone who has the address, which contains a random UUID.

## Prevention

- [x] New tests: every gallery route per role, false file types, and the headers, also on a 304
- [ ] When a new kind of user can sign in, look at every `AuthPermission()` without a role again

## Tests added

`tmbr-web/Tests/AppTests/Gallery/GalleryAccessTests.swift`
