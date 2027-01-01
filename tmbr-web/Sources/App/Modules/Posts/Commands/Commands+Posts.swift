import Foundation
import WebCore
import TmbrCore

extension Commands {
    var posts: Commands.Posts.Type { Commands.Posts.self }
}

extension Commands {
    struct Posts: CommandCollection, Sendable {
                
        let create: CommandFactory<PostInput, Post>
        
        let delete: CommandFactory<PostID, Void>
                
        let edit: CommandFactory<EditPostInput, Post>
        
        let fetch: CommandFactory<FetchParameters<PostID>, Post>
        
        let list: CommandFactory<ListPostsInput, [Post]>

        init(
            create: CommandFactory<PostInput, Post> = .createPost,
            delete: CommandFactory<PostID, Void> = .delete(\.posts, permission: \.delete),
            edit: CommandFactory<EditPostInput, Post> = .editPost,
            fetch: CommandFactory<FetchParameters<PostID>, Post> = .fetchPost,
            list: CommandFactory<ListPostsInput, [Post]> = .listPosts
        ) {
            self.create = create
            self.delete = delete
            self.edit = edit
            self.fetch = fetch
            self.list = list
        }
    }
}
