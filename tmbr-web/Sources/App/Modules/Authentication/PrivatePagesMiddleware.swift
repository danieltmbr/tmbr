import Vapor

/// Pages differ per person (the profile icon, drafts, private notes), so shared caches such as Cloudflare
/// must not store them. Pages that set their own `Cache-Control` keep it.
struct PrivatePagesMiddleware: AsyncMiddleware {

    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        let response = try await next.respond(to: request)
        if response.headers.contentType == .html, !response.headers.contains(name: .cacheControl) {
            response.headers.replaceOrAdd(name: .cacheControl, value: "private")
        }
        return response
    }
}
