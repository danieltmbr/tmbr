# Incident: Quote links open the wrong quote

**Date**: 2026-12-30
**Severity**: Medium
**Status**: Resolved

## What happened

For signed-out visitors, every `/quotes/:id` link tried opened the same quote, even one with an ID
that doesn't exist. Quote search always listed all quotes from published posts, whatever the search term.
Found while checking the quotes pages during the design migration (step 8).

No hidden content was exposed: both halves of the filter still required a public note or a published post.

## Root cause

`Permission.queryQuote` adds its visibility rule to the query as raw SQL of the form `(…) OR (…)`.
Fluent joins filters with `AND` and doesn't put parentheses around raw SQL. `AND` binds tighter than
`OR`, so `id = X AND (visible note) OR (visible post)` matched every quote of every published post.

It affected every quote query with another condition: a single quote, search and date paging.

## How it was fixed

The whole rule is wrapped in parentheses in `Permission+Quote.swift`.

## Prevention

- [x] New test: a quote's link opens that quote, and an unknown ID is a 404
- [x] New test: search only lists quotes that match
- [x] Process/doc change: `.claude/docs/database.md` says to wrap raw SQL that contains `OR`

## Tests added

`Tests/AppTests/Notes/QuoteAccessTests.swift`. The tests use several post quotes, because with a single
one the first test can't tell the right quote from the only quote.
