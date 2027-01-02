import Foundation
import Vapor
import WebAuth
import WebCore
import TmbrCore

struct PostViewModel: Encodable {
    
    private let attachment: PreviewResponse?

    private let author: String

    private let comments: CommentSectionViewModel?

    private let content: String

    private let id: Int?
    
    private let meta: HeadMetadata?

    private let publishDate: String
    
    private let title: String
    
    init(
        attachment: PreviewResponse?,
        author: String,
        comments: CommentSectionViewModel? = nil,
        content: String,
        id: Int?,
        meta: HeadMetadata? = nil,
        publishDate: String,
        title: String
    ) {
        self.attachment = attachment
        self.author = author
        self.comments = comments
        self.content = content
        self.id = id
        self.meta = meta
        self.publishDate = publishDate
        self.title = title
    }
    
    init(
        post: Post,
        markdownFormatter formatter: MarkdownFormatter,
        nameFormatter: NameFormatter = .author,
        attachment: PreviewResponse? = nil,
        comments: CommentSectionViewModel? = nil
    ) throws {
        let author = nameFormatter.format(
            givenName: post.$author.value?.firstName,
            familyName: post.$author.value?.lastName
        )
        self.init(
            attachment: attachment,
            author: author,
            comments: comments,
            content: formatter.format(post.content),
            id: post.id,
            meta: try HeadMetadata(post: post, author: author),
            publishDate: post.state == .published ? post.createdAt.formatted(.publishDate) : "Draft",
            title: post.title
        )
    }
}

extension Template where Model == PostViewModel {
    static let post = Template(name: "Posts/post")
}

extension Page {
    static var post: Self {
        Page(template: .post) { req in
            guard let postID = req.parameters.get("postID", as: Int.self) else {
                throw Abort(.badRequest)
            }
            let post = try await req.commands.posts.fetch(postID, for: .read)
            try await post.$author.load(on: req.commandDB)
            let attachment = post.attachment.map {
                PreviewResponse(preview: $0)
            }
            let comments = try await CommentSectionViewModel(target: .post(postID), request: req)
            return try PostViewModel(
                post: post,
                markdownFormatter: try await req.markdownFormatter(for: [post.content]),
                attachment: attachment,
                comments: comments
            )
        }
    }
}
