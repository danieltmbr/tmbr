# Incident: 31 failing web tests — a hijacked test helper, outdated roles, and real product bugs

**Date**: 2026-12-29
**Severity**: Medium
**Status**: Resolved

## What happened

Once the test suite could run again (incident 010), 31 issues failed in SessionTests, AlbumTests and ShallowCatalogueTests. Some of the failures came from the tests themselves. Others pointed at real problems users would hit.

## Root cause

1. **The test helper was being bypassed.** Our helper was called `withApp(_: (Application) async throws -> ())`, and VaporTesting also ships a public generic `withApp<T>(_: (Application) async throws -> T)`. A single-expression closure such as `{ app in try await app.testing().test(...) }` returns the `TestingApplicationTester` (a `@discardableResult`), so Swift picked **Vapor's** overload. That overload boots a bare app: no `configure`, no routes, no migrations. Every request returned 404. Multi-statement closures return `Void` and resolved to our helper, so only some tests were affected. That made it look like a flake rather than a mistake.
2. **The tests used outdated roles.** Creating catalogue items needs the `author` role (`AuthPermission.create`), but the tests signed in as `standard` users.
3. **Product: error pages were served with HTTP 200.** `RecoverMiddleware` rendered the error page, but the response kept the template's 200 status. Browsers, crawlers and `fetch()` saw 403/404 pages as successes. This also hid problem 2 in `signOut_clearsSession`: the test "passed" while it was actually getting a 403 page.
4. **Product: the sign-in link on editor errors was broken.** All 8 editor error handlers linked to `/signin?return=…`, but the sign-in page reads `redirectReturn`. After signing in, users weren't sent back to the editor.
5. **Product: a signed-out submit got a confusing message.** If the session expired while editing, the CSRF check ran first and showed "You don't have permission to perform this action." instead of asking the user to sign in. The 403's actual reason ("Invalid form token…" or the permission's message) was also replaced with a generic one.

## How it was fixed

- Renamed the helper to `withTestApp`, so it can't collide with VaporTesting's `withApp`.
- Tests that create items now sign in as `.author`. "Other user" accounts stay `.standard`, so the ownership checks still mean something.
- `RecoverMiddleware`: a recovered response that would go out as 200 now carries the error's status. Redirect recoveries, such as 303 to `/signin`, keep their own status.
- Editor error handlers:
  - The sign-in link uses `URLQueryItem.redirectReturnKey`.
  - 403 errors show their own reason.
  - A failed CSRF check for a signed-out user throws 401, so the form re-renders with the input kept and a sign-in link.
- Form-posting tests encode as `.urlEncodedForm`, which is what browsers send.

## Prevention

- [x] New test: `Tests/AppTests/Web/ErrorPageTests.swift`. Error pages carry 404/403 statuses, and sign-in redirects stay 303.
- [x] New test: unauthenticated editor POSTs keep the input and link to `/signin?redirectReturn=<editor>`.
- [x] Process/doc change: `tmbr-web/CLAUDE.md` says to use `withTestApp`. Don't name test helpers after VaporTesting/XCTVapor API (`withApp`, `test`, `sendRequest`).

## Tests added

- `tmbr-web/Tests/AppTests/Web/ErrorPageTests.swift`
- `AlbumTests.unauthenticated_createPost_asksToSignIn`, `ShallowCatalogueTests.unauthenticated_postNew_asksToSignIn`
