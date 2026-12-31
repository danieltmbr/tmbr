import WebCore
import Fluent
import Vapor
import WebAuth
import TmbrCore

final class Post: Model, @unchecked Sendable {

    typealias State = PostState
    
    static let schema = "posts"
    
    @OptionalParent(key: "attachment_id")
    var attachment: Preview?
    
    @Parent(key: "author_id")
    var author: User

    @Field(key: "content")
    var content: String

    @Field(key: "created_at")
    var createdAt: Date

    @Field(key: "language")
    var language: Language

    @ID(custom: "id", generatedBy: .database)
    var id: Int?

    @OptionalField(key: "published_at")
    var publishedAt: Date?

    @Field(key: "state")
    var state: State

    /// Author's own description for search results and link previews.
    /// When `nil`, the opening of the post is used.
    @OptionalField(key: "summary")
    var summary: String?

    @Field(key: "title")
    var title: String

    @Field(key: "type")
    var type: PostType

    @Timestamp(key: "updated_at", on: .update)
    private(set) var updatedAt: Date?

    @Children(for: \.$post)
    private(set) var quotes: [Quote]

    init() {}

    init(
        attachmentID: UUID? = nil,
        authorID: UserID,
        content: String,
        createdAt: Date = .now,
        id: Int? = nil,
        language: Language = .en,
        state: State = .draft,
        summary: String? = nil,
        title: String,
        type: PostType
    ) {
        self.$attachment.id = attachmentID
        self.$author.id = authorID
        self.content = content
        self.createdAt = createdAt
        self.id = id
        self.language = language
        self.state = state
        self.summary = summary
        self.title = title
        self.type = type
    }
}

extension QueryBuilder where Model == Post {
    /// Keeps only what anyone may read. Every anonymous listing (sitemap, feeds) goes through this.
    @discardableResult
    func published() -> Self {
        filter(\.$state == .published)
    }
}

extension Post: TimestampedModel {
    static var createdAtPath: KeyPath<Post, FieldProperty<Post, Date>> { \.$createdAt }
}

extension Post: LanguageFilterable {
    static var languageKeyPath: KeyPath<Post, FieldProperty<Post, Language>> { \.$language }
}
