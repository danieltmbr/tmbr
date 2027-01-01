# Incident: One request could stop the server

**Date**: 2026-12-31
**Severity**: High
**Status**: Resolved in v3.2.0

## What happened

A request with a specially made token stopped the whole server, without signing in. Heroku starts it again, but the request could be repeated. No data was exposed.

GitHub reported it as soon as `Package.resolved` was committed in #261, which lets it compare our package versions with known vulnerabilities. We don't know of a case where it was used, but the logs weren't searched for it.

## Root cause

- `jwt-kit` before 5.8 converted every whole number in a token's header to an `Int`, without checking that it fits. Swift stops the process when it doesn't. The header is read before the signature is checked, so any token will do.
- `AppleSignInTokenParser` reads the token of every request that has one, and the sign-in callback reads the `state` it is given.
- `Package.swift` only allowed `swift-crypto` 3, while the fixed `jwt-kit` needs at least 4.1. Updating the packages therefore kept the old version, without saying so.

Of the other three alerts, the one about tokens made for another app didn't apply: the server already checks that. The remaining two weren't looked into, only fixed.

## How it was fixed

- `jwt-kit` 5.9.2, with `jwt` 5.2.0, `swift-crypto` 4.5.2 and `swift-nio-http2` 1.47.0
- Swift 6.2.4 on Heroku, which the new `jwt-kit` needs

The first deploy of this failed, see 031.

## Prevention

- [x] New test: such a token is answered with 403. With the old version it stopped the test process
- [x] `Package.resolved` is committed, so GitHub reports vulnerable versions
- [ ] When GitHub reports a package, check that the update really reaches the fixed version. A limit in `Package.swift` can hold it back

## Tests added

`tmbr-web/Tests/AppTests/Auth/SignInCallbackTests.swift`
