import WebCore
import Fluent
import Vapor
import Foundation
import WebAuth
import TmbrCore

/// A comment on a page-level entity: a post or a catalogue item.
///
/// The two target columns are `fileprivate`: the only way to set or read what a comment
/// is attached to is `CommentTarget` (`init(target:...)`, `requireTarget()`, `filter(_:)`).
/// The database guarantees exactly one target column is set (`comments_single_target` CHECK).
final class Comment: Model, @unchecked Sendable {

    typealias Status = CommentStatus

    static let schema = "comments"

    @ID(key: .id)
    var id: UUID?

    @OptionalParent(key: "post_id")
    fileprivate var post: Post?

    @OptionalParent(key: "preview_id")
    fileprivate var preview: Preview?

    /// `nil` when the author deleted their account and chose to keep their comments.
    @OptionalParent(key: "author_id")
    private(set) var author: User?

    @Field(key: "body")
    var body: String

    @Field(key: "status")
    var status: Status

    @Field(key: "created_at")
    private(set) var createdAt: Date

    /// Set when the author changes the body. Distinct from `updatedAt`, which moderation also bumps.
    @OptionalField(key: "edited_at")
    var editedAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    private(set) var updatedAt: Date?

    init() {}

    init(
        id: UUID = UUID(),
        target: CommentTarget,
        authorID: UserID,
        body: String,
        status: Status,
        createdAt: Date = .now
    ) {
        self.id = id
        switch target {
        case .post(let postID):
            self.$post.id = postID
        case .catalogueItem(let previewID):
            self.$preview.id = previewID
        }
        self.$author.id = authorID
        self.body = body
        self.status = status
        self.createdAt = createdAt
    }

    /// The public name shown next to the comment. Requires `author` to be eager loaded.
    var authorName: String {
        guard let author else { return "Deleted user" }
        return author.publicName ?? "Anonymous"
    }

    func requireTarget() throws -> CommentTarget {
        if let postID = $post.id { return .post(postID) }
        if let previewID = $preview.id { return .catalogueItem(previewID) }
        throw Abort(.internalServerError, reason: "Comment \(id?.uuidString ?? "?") has no target")
    }
}

extension Comment: TimestampedModel {
    static var createdAtPath: KeyPath<Comment, FieldProperty<Comment, Date>> { \.$createdAt }
}

extension QueryBuilder where Model == Comment {

    /// Restricts the query to comments attached to `target`.
    @discardableResult
    func filter(_ target: CommentTarget) -> Self {
        switch target {
        case .post(let postID):
            filter(\.$post.$id == postID)
        case .catalogueItem(let previewID):
            filter(\.$preview.$id == previewID)
        }
    }
}
