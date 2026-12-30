# Incident: Creating or editing an item through the API stopped the server

**Date**: 2026-12-30
**Severity**: Medium
**Status**: Resolved

## What happened

`POST` and `PUT` on the catalogue item routes, and promoting a track, ended in a fatal error instead of a response. The website's editors use other routes and weren't affected.

## Root cause

The responses embed the owner and the notes with their authors. The routes loaded some relations by hand but not these, and Fluent traps when an unloaded `@Parent` is read.

## How it was fixed

The routes return the item from the fetch command and the notes from the notes query, which load everything the responses need.

## Prevention

- [x] New tests: create and edit for all six item types, with a cover and a note, and promoting a track
- [x] Rule: build responses from the fetch command's result instead of loading relations in the route

## Tests added

`tmbr-web/Tests/AppTests/Catalogue/CatalogueAPITests.swift`
