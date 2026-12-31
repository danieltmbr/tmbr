import Foundation
import Vapor
import Leaf
import WebAuth
import WebCore

/// The sign-in link that returns to the current page: `#signInLink()` → `/signin?redirectReturn=/posts/59`.
/// Empty when signed in, so a template can also use it to tell the two apart.
///
/// Every page shares the toolbar that needs this. As a tag it reads the request, so no view model has to carry it.
struct SignInLinkTag: LeafTag {

    func render(_ context: LeafContext) throws -> LeafData {
        guard let request = context.request else {
            return .string("/signin")
        }
        guard !request.auth.has(User.self) else {
            return .nil(.string)
        }
        // The sign-in page keeps the return path it was opened with.
        let returnPath = request.url.path == "/signin"
            ? request.redirectReturnDestination
            : request.url.string
        var link = URLComponents()
        link.path = "/signin"
        link.queryItems = [.redirectReturn(path: returnPath?.localPath ?? "/")]
        return .string(link.string)
    }
}
