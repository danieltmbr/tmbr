import TmbrCore

extension CommentTarget {

    /// Web page the comments are shown on. A song, book etc. redirects from here to its own page.
    var webPath: String {
        switch self {
        case .post(let postID):
            "/posts/\(postID)"
        case .catalogueItem(let previewID):
            "/catalogue/item/\(previewID.uuidString)"
        }
    }

    /// Where the web comment form posts to.
    var commentsWebPath: String {
        "\(webPath)/comments"
    }
}
