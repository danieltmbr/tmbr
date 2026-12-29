import Foundation

/// Body of `POST /api/posts/:postID/comments`, `POST /api/catalogue/:previewID/comments`
/// and `PATCH /api/comments/:id`.
public struct CommentPayload: Codable, Sendable {

    public let body: String

    public init(body: String) {
        self.body = body
    }
}

/// Body of `POST /api/comments/:id/moderate`.
public struct CommentModerationPayload: Codable, Sendable {

    public let status: CommentStatus

    public init(status: CommentStatus) {
        self.status = status
    }
}

/// Body of `PUT /api/account/display-name` — the name shown next to the user's comments.
public struct DisplayNamePayload: Codable, Sendable {

    public let displayName: String

    public init(displayName: String) {
        self.displayName = displayName
    }
}
