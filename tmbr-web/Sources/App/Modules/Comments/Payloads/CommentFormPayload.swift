import Vapor

/// Web form for creating or editing a comment.
struct CommentFormPayload: Content {

    let body: String

    /// Honeypot: hidden from people, so only bots fill it in.
    let website: String?

    let _csrf: String?
}
