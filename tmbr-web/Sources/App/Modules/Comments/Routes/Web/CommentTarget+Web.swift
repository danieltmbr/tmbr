import TmbrCore

extension CommentTarget {

    /// Web page the comments are shown on.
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
