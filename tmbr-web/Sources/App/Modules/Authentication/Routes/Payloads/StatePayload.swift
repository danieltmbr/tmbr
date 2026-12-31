import Crypto
import Foundation
import JWT
import Vapor

/// Travels to Apple and back during a web sign-in, signed by this site.
struct StatePayload: JWTPayload {

    static let lifetime: TimeInterval = 5 * 60

    /// Random value, also kept in the browser's sign-in cookie and in Apple's identity token.
    let n: String

    /// Where to go after signing in. The session can't carry it: Apple's answer comes from another site,
    /// so the browser sends it without the session cookie.
    let r: String?

    let iat: IssuedAtClaim
    let exp: ExpirationClaim

    func verify(using algorithm: some JWTAlgorithm) async throws {
        try exp.verifyNotExpired()
    }

    /// Whether Apple's token was made for this sign-in. Apple may return the nonce as it was sent, or hashed.
    func matches(nonce: String?) -> Bool {
        nonce == n || nonce == SHA256.hash(data: Data(n.utf8)).hex
    }
}
