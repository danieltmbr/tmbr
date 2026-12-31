# Incident: Push subscriptions accepted any address

**Date**: 2026-12-31
**Severity**: Medium
**Status**: Resolved in v3.1.0

## What happened

Anyone could store any address as a push subscription, without signing in and as often as they liked. The server then sent a request to each one whenever something was published. A browser that subscribed again was also stored again, so it could get the same notification more than once.

It was found in a review. All subscriptions in production were at Google's and Apple's push services when this was fixed, so there is no sign that it was used.

## Root cause

`POST /api/notifications/web-push/subscription` saved the decoded body as it was. Subscribing without an account is intended, but nothing checked the address or the keys, and the table had no unique constraint.

## How it was fixed

- Only `https` addresses at the push services of Google, Mozilla, Apple and Microsoft are accepted, with keys that can be used to send.
- Subscribing again updates the subscription. A migration removed duplicates and added a unique index.
- `NotificationService` skips stored addresses at other hosts.
- Cloudflare limits how often one IP address can call the route: 5 requests in 10 seconds.

A browser with a push service of its own would be refused until it is added to `WebPushSubscription+Validation.swift`.

## Prevention

- [x] New tests: other hosts, unusable keys, subscribing twice, and the migration with duplicates
- [x] The rate limit was checked on the live site

## Tests added

`tmbr-web/Tests/AppTests/Notifications/PushSubscriptionTests.swift`
