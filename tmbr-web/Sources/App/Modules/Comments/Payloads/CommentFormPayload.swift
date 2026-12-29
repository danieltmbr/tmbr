import Vapor

/// Web form for creating or editing a comment.
struct CommentFormPayload: Content {

    let body: String

    /// Honeypot: hidden from people, so only bots fill it in.
    let website: String?

    let _csrf: String?
}

/// Web form for choosing a display name from the comments section.
struct DisplayNameFormPayload: Content {

    let displayName: String

    /// Local path to go back to, e.g. `/posts/12#comments`.
    let returnPath: String?

    let _csrf: String?
}

/// Web form for approving or hiding a comment from the moderation queue.
struct ModerationFormPayload: Content {

    let status: String

    let _csrf: String?
}
