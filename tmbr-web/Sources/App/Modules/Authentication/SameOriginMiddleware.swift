import Vapor
import WebAuth

/// Rejects writes that another site makes in a signed-in person's browser.
///
/// The browser adds the session cookie to those requests too, and also says where they come from.
/// Requests with an `Authorization` header pass: a browser never adds one by itself.
struct SameOriginMiddleware: AsyncMiddleware {

    private let methods: [HTTPMethod] = [.POST, .PUT, .PATCH, .DELETE]

    /// Apple answers a sign-in with a form sent from its own site. The sign-in cookie protects it.
    private let exempted: [String] = ["/apple/auth"]

    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        guard methods.contains(request.method),
              request.auth.has(User.self),
              !request.headers.contains(name: .authorization),
              !exempted.contains(request.url.path),
              !isFromThisSite(request)
        else {
            return try await next.respond(to: request)
        }
        request.logger.warning("Rejected a write from another site", metadata: [
            "origin": "\(request.headers.first(name: .origin) ?? "none")",
            "fetchSite": "\(request.headers.first(name: "Sec-Fetch-Site") ?? "none")"
        ])
        throw Abort(.forbidden, reason: "This request didn't come from this site. Please reload the page and try again.")
    }

    private func isFromThisSite(_ request: Request) -> Bool {
        if let site = request.headers.first(name: "Sec-Fetch-Site") {
            return site == "same-origin"
        }
        // Older browsers only send the origin.
        guard let origin = request.headers.first(name: .origin),
              let host = request.headers.first(name: .host) else {
            return false
        }
        return ["https://\(host)", "http://\(host)"].contains(origin)
    }
}
