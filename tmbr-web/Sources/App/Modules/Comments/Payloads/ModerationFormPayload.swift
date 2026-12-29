import Vapor

/// Web form for approving or hiding a comment from the moderation queue.
struct ModerationFormPayload: Content {

    let status: String

    /// Local path to go back to when moderating in place, e.g. `/posts/12#comments`.
    /// Without it the queue reloads.
    let returnPath: String?

    let _csrf: String?
}
