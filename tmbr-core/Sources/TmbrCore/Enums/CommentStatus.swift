import Foundation

/// Moderation state of a comment.
///
/// - `pending`: awaiting approval. Only a user's first comment ever starts here;
///   once one of their comments is published they are trusted and later comments publish instantly.
/// - `published`: visible to everyone who can see the comment's target.
/// - `hidden`: removed by a moderator; visible to no one but admins.
public enum CommentStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case published
    case hidden
}
