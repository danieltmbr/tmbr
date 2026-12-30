# Incident: Editors never save a note's language

**Date**: 2026-12-30
**Severity**: Medium
**Status**: Resolved

## What happened

A note written in the editor of a song, album, book, movie, podcast, playlist or catalogue item was always saved as English, even with "hu" selected. Changing the language of an existing note in an editor did nothing. Setting it on the item's own page worked.

Notes saved with the wrong language also show up under the wrong language in the filter.

## Root cause

The same omission as bug 1 in [003](003-language-picker-regressions.md), in the code next to it. That fix covered the notes added on an item's page. The editors decode the language too, but didn't pass it on:

- New items: `NoteInput(body:access:)` had no language and fell back to `.en`.
- Edited items: `SyncNoteEntry` had no language at all, so `SyncNotesCommand` couldn't save it, or notice that it was the only change.

The API controllers had the same gaps, including for single notes.

The default values made this easy to miss: leaving out the language compiled without a warning.

## How it was fixed

- Every web and API controller passes the language on.
- The language has no default value anymore in `NoteInput`, `CreateNoteInput`, `EditNoteInput` and `SyncNoteEntry`, so leaving it out is a compile error.
- When a request has no language, an existing note keeps the one it has and a new note is English, as before.

Notes already saved with the wrong language are not changed.

## Prevention

- [x] New test: every editor saves the language of a new note, a changed note, and a note added while editing. It goes through the real forms, as the same mistake happened twice.
- [x] Long-term fix: no default value for the language in the inputs of the note commands.

## Tests added

`Tests/AppTests/Notes/NoteLanguageTests.swift`
