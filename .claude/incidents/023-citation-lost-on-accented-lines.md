# Incident: Citations lost their text on lines with accented letters

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Fixed, not deployed yet

## What happened

A citation on the same line as an accented letter, dash or emoji lost its reference text, and could garble the text around it.

## Root cause

swift-markdown gives columns in UTF-8 bytes. `CitationMarkdownFormatter` counted characters, so every multi-byte character moved the range it cut out.

## How it was fixed

Columns are counted in UTF-8 bytes.

## Prevention

- [x] New tests: accented letters, emoji, two citations on a line, and inline placement

## Tests added

`web-core/Tests/CoreWebTests/Markdown/CitationPlacementTests.swift`
