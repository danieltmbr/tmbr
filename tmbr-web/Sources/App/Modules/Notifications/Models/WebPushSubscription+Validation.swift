import Foundation
import Vapor
import WebPush

/// Anyone can subscribe without signing in, and the server later sends requests to every stored endpoint.
extension WebPushSubscription {

    private static let endpointMaximumLength = 2_048

    private static let preferencesMaximumLength = 500

    /// The push services of the browsers: Chrome and most others, Firefox, Safari, Edge.
    private static let pushServices = [
        "fcm.googleapis.com",
        "updates.push.services.mozilla.com",
        "*.push.apple.com",
        "*.notify.windows.com"
    ]

    var hasKnownPushService: Bool {
        guard let address = URLComponents(string: endpoint),
              address.scheme == "https",
              address.user == nil, address.password == nil, address.port == nil,
              let host = address.host?.lowercased() else {
            return false
        }
        return Self.pushServices.contains { service in
            service.hasPrefix("*") ? host.hasSuffix(service.dropFirst()) : host == service
        }
    }

    func validate() throws {
        guard endpoint.count <= Self.endpointMaximumLength, hasKnownPushService else {
            throw Abort(.badRequest, reason: "Unknown push service")
        }
        guard languages.count <= Self.preferencesMaximumLength, contentTypes.count <= Self.preferencesMaximumLength else {
            throw Abort(.badRequest, reason: "Invalid notification preferences")
        }
        let keys = try? UserAgentKeyMaterial(publicKey: p256dh, authenticationSecret: auth)
        // The Push API defines the secret as 16 bytes.
        guard keys?.authenticationSecret.count == 16 else {
            throw Abort(.badRequest, reason: "Invalid subscription keys")
        }
    }
}
