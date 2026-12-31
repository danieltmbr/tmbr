import Vapor

extension HTTPCookies {

    static let signInName = "signin_nonce"

    /// Ties a sign-in to the browser that started it. `nil` when that browser didn't open the sign-in page.
    var signInNonce: String? {
        self[Self.signInName]?.string
    }
}

extension HTTPCookies.Value {

    /// The only cookie that is sent with requests from other sites: Apple's answer is one.
    static func signIn(nonce: String) -> Self {
        .signIn(string: nonce, maxAge: Int(StatePayload.lifetime))
    }

    static let signedIn: Self = .signIn(string: "", maxAge: 0)

    private static func signIn(string: String, maxAge: Int) -> Self {
        .init(
            string: string,
            maxAge: maxAge,
            path: "/apple/auth",
            isSecure: true,
            isHTTPOnly: true,
            sameSite: HTTPCookies.SameSitePolicy.none
        )
    }
}
