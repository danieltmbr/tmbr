@testable import Backend
import VaporTesting
import Testing
import Crypto
import Fluent
import Foundation
import Vapor

@Suite("Notifications — push subscriptions", .serialized)
struct PushSubscriptionTests {

    private struct Subscription: Content {
        struct Keys: Content {
            var p256dh = Data(P256.KeyAgreement.PrivateKey().publicKey.x963Representation).base64URL
            var auth = Data(repeating: 7, count: 16).base64URL
        }
        var endpoint: String
        var keys = Keys()
        var languages: [String] = []
        var contentTypes = ["post"]
    }

    private func subscribe(_ subscription: Subscription, app: Application) async throws -> HTTPStatus {
        var status = HTTPStatus.ok
        try await app.testing().test(.POST, "/api/notifications/web-push/subscription", beforeRequest: { req in
            try req.content.encode(subscription)
        }) { res async in status = res.status }
        return status
    }

    @Test("Browsers' push services are accepted", arguments: [
        "https://fcm.googleapis.com/fcm/send/abc:def",
        "https://updates.push.services.mozilla.com/wpush/v2/abc",
        "https://web.push.apple.com/abc",
        "https://wns2-par02p.notify.windows.com/w/?token=abc"
    ])
    func pushServicesAreAccepted(endpoint: String) async throws {
        try await withTestApp { app async throws in
            #expect(try await subscribe(Subscription(endpoint: endpoint), app: app) == .created)
        }
    }

    @Test("Other addresses are rejected", arguments: [
        "https://example.com/abc",
        "http://fcm.googleapis.com/fcm/send/abc",
        "https://fcm.googleapis.com.example.com/abc",
        "https://evilnotify.windows.com/abc",
        "https://fcm.googleapis.com@example.com/abc",
        "https://fcm.googleapis.com:8443/abc",
        "https://127.0.0.1/abc",
        "https://[::1]/abc",
        "fcm.googleapis.com",
        "https://fcm.googleapis.com/" + String(repeating: "a", count: 3_000)
    ])
    func otherAddressesAreRejected(endpoint: String) async throws {
        try await withTestApp { app async throws in
            #expect(try await subscribe(Subscription(endpoint: endpoint), app: app) == .badRequest)
            #expect(try await WebPushSubscription.query(on: app.db).count() == 0)
        }
    }

    @Test("Keys that can't be used to send are rejected")
    func badKeysAreRejected() async throws {
        try await withTestApp { app async throws in
            var subscription = Subscription(endpoint: "https://web.push.apple.com/abc")
            subscription.keys.p256dh = "abc"
            #expect(try await subscribe(subscription, app: app) == .badRequest)
            subscription = Subscription(endpoint: "https://web.push.apple.com/abc")
            subscription.keys.auth = String(repeating: "a", count: 10_000)
            #expect(try await subscribe(subscription, app: app) == .badRequest)
        }
    }

    @Test("Subscribing again updates the subscription instead of adding one")
    func subscribingTwiceKeepsOneRow() async throws {
        try await withTestApp { app async throws in
            var subscription = Subscription(endpoint: "https://web.push.apple.com/abc")
            #expect(try await subscribe(subscription, app: app) == .created)
            subscription.keys = .init()
            subscription.languages = ["hu"]
            #expect(try await subscribe(subscription, app: app) == .created)
            let stored = try await WebPushSubscription.query(on: app.db).all()
            #expect(stored.count == 1)
            #expect(stored.first?.languages == "hu")
            #expect(stored.first?.p256dh == subscription.keys.p256dh)
        }
    }

    @Test("The migration keeps one row per endpoint, also with old rows of any length")
    func migrationRemovesDuplicates() async throws {
        try await withTestApp { app async throws in
            let migration = AddUniqueWebPushSubscriptionEndpoint()
            try await migration.revert(on: app.db)
            let long = "https://example.com/" + (0..<2_000).map { "\($0)" }.joined()
            for endpoint in ["a", "a", "a", "b", long, long] {
                try await WebPushSubscription(endpoint: endpoint, p256dh: "", auth: "").save(on: app.db)
            }
            try await migration.prepare(on: app.db)
            let endpoints = try await WebPushSubscription.query(on: app.db).all().map(\.endpoint)
            #expect(endpoints.sorted() == ["a", "b", long])
            await #expect(throws: (any Error).self) {
                try await WebPushSubscription(endpoint: "a", p256dh: "", auth: "").save(on: app.db)
            }
        }
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
