# Incident: Citation markers dropped onto their own line after whitespace preservation

**Date**: 2026-12-02
**Severity**: Low
**Status**: Resolved

## What happened

After v2.6.1, the superscript reference marker that follows a quoted sentence in a post
rendered on a new line under the quote instead of right after the last word. The quote
pages had a quieter cousin of the same bug: every hard line break inside a quote was
followed by a blank line.

## Root cause

Both are consequences of making single newlines visible (`white-space: pre-wrap` on the
web in v2.6.0, promoted hard breaks in the app in v2.6.1), applied to markup whose
*authoring convention* relied on newlines collapsing:

1. Cite spans are written on their own line under the quoted text:
   ```markdown
   > No half-truths, just naked minds.
   > ^[Someone](cite: book)
   ```
   The soft break between the two lines used to collapse to a space, so the marker sat
   inline. Under `pre-wrap` the newline is a line break, so the marker moved down.

2. swift-markdown's `HTMLFormatter` emits `<br />\n` for a hard break. Under `pre-wrap`
   the trailing `\n` is a second break. `QuoteExtractor` stores every line of a quote body
   with a hard break, so the quote pages doubled every break. The live quotes listing had 35
   such `<br />\n` sequences at the time of the fix.

The v2.6.1 work verified the poem it was written for and the interior-spacing cases, but
not the citation convention or the quote pages, which are the other places where authored
newlines matter.

## How it was fixed

- `String.rangeAttachingCitation(at:)` in `tmbr-core` widens a cite span's range backward
  over its line break, quote markers, indentation and any hard-break marker on the previous
  line, when the span is alone on its line and the previous line has text. Both
  `CitationMarkdownFormatter` (web, `.endOfDocument` only) and `MarkdownFootnotes` (app)
  replace that widened range, so the marker lands directly after the cited word on every
  platform. Inline placement (quote pages) is untouched: there the citation is meant to be a
  separate attribution line.
- `CitationMarkdownFormatter` strips the newline `HTMLFormatter` emits after `<br />`.

Also in the same change, unrelated to rendering: `app-api` referenced `PostSearchQuery`,
which #230 replaced with `PostsQuery`, and `CatalogueTab` bound a non-optional
`secondaryInfo` with `if let`. Both had left the native packages unbuildable since July.

## Prevention

- [x] New test: `CitationAttachmentTests` in `tmbr-core` covers own-line spans in block
      quotes, nested quotes, hard-break markers, CRLF, inline spans, blank-line separation and
      document start.
- [x] New test: `CitationPlacementTests` in `web-core` asserts the rendered HTML for the
      reported quote, multi-line quotes, blank-line separation, inline placement and hard
      breaks.
- [x] New test: `MarkdownFootnotesTests` in `app-core` asserts the app-side rewrite.
- [ ] End-to-end test: `PostRenderingTests` in `tmbr-web` renders a published post through
      `GET /posts/:id` and asserts all three conventions in the final HTML. **It could not be
      executed yet**: the backend test suite cannot boot against a fresh database (see below),
      and the local scheme database is in a half-reverted state (migrations recorded, `quotes`
      table missing). Run it once the test database story is fixed.
- [ ] Process/doc change: a change to how newlines render must be checked against all three
      authored-newline conventions: poem indentation, own-line cite spans, and stored quote
      bodies with hard breaks.
- [ ] Long-term: the native packages do not build from the command-line toolchain
      (SwiftData macros need the Xcode toolchain: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build`).
      Document this in `tmbr-app/CLAUDE.md` so compile checks are not skipped.

## Found along the way: the backend test suite cannot run on a fresh database

`withApp` calls `autoMigrate()` on an empty database, but commit 853ebe3 ("Turn on auto
migrate", 2025-11-30) deleted the migrations that create `users`, `posts`, `gallery` and
`web_push_subscriptions`, because production already had those tables. Every later
migration therefore assumes a production-shaped database. Bootstrapping a throwaway
`tmbr_test` database with the deleted schemas (recovered from git) surfaced three more
ordering assumptions in turn:

1. `AddWebPushSubscriptionLanguages` alters a table nothing creates.
2. `SeedQuotesFromContent` (Notes module) selects posts with `language`/`published_at`
   before the Posts module's column migrations run.
3. A later migration re-adds `posts.attachment_id` as `UUID` without dropping the original
   `int` column that `AddPostAttachment` (also deleted) created.

Each of these ran fine in production because deploys applied them in separate batches
against the live schema. Options worth discussing: restore the baseline migrations as
idempotent `CREATE TABLE IF NOT EXISTS` raw SQL (precedent: #172 made column adds
idempotent), or have the test helper load a schema snapshot before `autoMigrate`. Either is a
separate change; it is not attempted here.

The stale `AppTests.swift` (Vapor template `Todo` tests) and the four stale files in
`app-core/Tests/CoreAppTests` (pre-restructure `SongRecord`/`CatalogueStore`/`PostRecord`
APIs) also stop their test targets from compiling and should be deleted or rewritten.

## Tests added

- `tmbr-core/Tests/TmbrCoreTests/CitationAttachmentTests.swift`
- `web-core/Tests/CoreWebTests/Markdown/CitationPlacementTests.swift`
- `app-core/Tests/CoreAppTests/MarkdownFootnotesTests.swift`
- `tmbr-web/Tests/AppTests/Posts/PostRenderingTests.swift` (not yet executed, see above)
