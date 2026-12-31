import WebCore
import Foundation
import Vapor
import Fluent
import WebAuth
import TmbrCore

struct PostItemViewModel: Content {
    private let id: Int

    private let title: String

    private let publishDate: String

    init(id: Int, title: String, publishDate: String) {
        self.id = id
        self.title = title
        self.publishDate = publishDate
    }

    init(post: Post) throws {
        self.init(
            id: try post.requireID(),
            title: post.title,
            publishDate: (post.publishedAt ?? post.createdAt).formatted(.publishDate)
        )
    }
}

struct PostsViewModel: Encodable, Sendable {

    private let panels: [FilterPanelViewModel]

    private let meta: HeadMetadata?

    private let posts: [PostItemViewModel]

    private let term: String?

    private let compose: ComposePopupViewModel?

    init(
        meta: HeadMetadata? = nil,
        panels: [FilterPanelViewModel],
        posts: [Post],
        term: String?,
        compose: ComposePopupViewModel?
    ) {
        self.meta = meta
        self.panels = panels
        self.posts = posts.compactMap { post in
            guard let id = post.id else { return nil }
            return PostItemViewModel(
                id: id,
                title: post.title,
                publishDate: (post.publishedAt ?? post.createdAt).formatted(.publishDate)
            )
        }
        self.term = term
        self.compose = compose
    }
}

extension FilterItemViewModel {
    init(postType: PostType) {
        switch postType {
        case .poem:
            self.init(icon: "append.page", label: "Poems", value: postType.rawValue)
        case .essay:
            self.init(icon: "text.page", label: "Essays", value: postType.rawValue)
        }
    }
}

extension Template where Model == PostsViewModel {
    static let posts = Template(name: "Posts/posts")
}

extension Page {
    static var posts: Self {
        Page(template: .posts) { req in
            let query = try req.query.decode(PostQueryPayload.self)
            let posts = try await req.commands.posts.list(ListPostsInput(term: query.term, types: query.selectedTypes, page: nil))
            let compose = ComposePopupViewModel(req.permissions.compose(.standard))
            let typeItems = PostType.allCases.map { type in
                FilterItemViewModel(postType: type).check(query.selectedTypes?.contains(type) ?? true)
            }
            return PostsViewModel(
                meta: try .home(),
                panels: [.types(typeItems)],
                posts: posts,
                term: query.term,
                compose: compose
            )
        }
    }

    static var drafts: Self {
        Page(template: .posts) { req in
            let user = try await req.permissions.posts.drafts()
            let posts = try await Post.query(on: req.db)
                .filter(\.$state == .draft)
                .filter(\.$author.$id == user.userID)
                .sort(\.$createdAt, .descending)
                .all()
            let compose = ComposePopupViewModel(req.permissions.compose(.standard))
            return PostsViewModel(panels: [], posts: posts, term: nil, compose: compose)
        }
    }
}
