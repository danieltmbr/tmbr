import Vapor

/// Web form for choosing a display name from the comments section.
struct DisplayNameFormPayload: Content {

    let displayName: String

    /// Local path to go back to, e.g. `/posts/12#comments`.
    let returnPath: String?

    let _csrf: String?
}
