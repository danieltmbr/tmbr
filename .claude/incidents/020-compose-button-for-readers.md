# Incident: Readers saw the compose button

**Date**: 2026-12-31
**Severity**: Low
**Status**: Resolved

## What happened

Signed-in readers saw the compose button on the blog and the catalogue. Its menu had one item, "URL from clipboard", which led to a page they weren't allowed to open. They could not create anything.

## Root cause

The button shows when at least one compose action is allowed. In `ComposeDefinition.standard`, the clipboard action used `AuthPermission()`, which only asks for a signed-in user. Every other action asks for the author or admin role.

While testing this, `/music/new` turned out to answer a signed-in reader with 401 instead of 403. That leads to sign-in, which now sends signed-in people back to where they came from: an endless redirect. It was caught before release.

## How it was fixed

The clipboard action needs the same permission as the others. `/music/new` answers 403 to someone who is signed in.

## Prevention

- [x] New test: the button is on every list for authors and admins, and on none for readers and visitors
- [x] New test: every editor answers a reader with 403

## Tests added

`tmbr-web/Tests/AppTests/Web/ComposeButtonTests.swift`
