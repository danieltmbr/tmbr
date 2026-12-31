import Foundation

public struct CommentResponse: Codable, Sendable {

    public struct Author: Codable, Sendable {

        public let id: UserID

        public let displayName: String

        public init(id: UserID, displayName: String) {
            self.id = id
            self.displayName = displayName
        }
    }

    public let id: CommentID

    /// `nil` when the author deleted their account and kept their comments: show "Deleted user".
    public let author: Author?

    public let body: String

    public let created: Date

    /// Set when the body was changed after the comment was created.
    public let edited: Date?

    public let status: CommentStatus

    public let target: CommentTarget

    public init(
        id: CommentID,
        author: Author?,
        body: String,
        created: Date,
        edited: Date?,
        status: CommentStatus,
        target: CommentTarget
    ) {
        self.id = id
        self.author = author
        self.body = body
        self.created = created
        self.edited = edited
        self.status = status
        self.target = target
    }
}
