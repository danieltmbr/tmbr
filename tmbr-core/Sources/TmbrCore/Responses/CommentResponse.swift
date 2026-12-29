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

    public let author: Author

    public let body: String

    public let created: Date

    /// Set when the body was changed after the comment was created.
    public let edited: Date?

    /// True when the requesting user wrote this comment.
    public let isOwn: Bool

    public let status: CommentStatus

    public let target: CommentTarget

    public init(
        id: CommentID,
        author: Author,
        body: String,
        created: Date,
        edited: Date?,
        isOwn: Bool,
        status: CommentStatus,
        target: CommentTarget
    ) {
        self.id = id
        self.author = author
        self.body = body
        self.created = created
        self.edited = edited
        self.isOwn = isOwn
        self.status = status
        self.target = target
    }
}
