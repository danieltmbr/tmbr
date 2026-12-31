import Foundation
import TmbrCore
import WebAuth
import Vapor

extension UserResponse {

    /// The full name is public only for the site's authors, whose work carries it. A reader's never is.
    init(user: User) {
        self.init(
            id: user.id!,
            firstName: user.isSiteAuthor ? user.firstName : nil,
            lastName: user.isSiteAuthor ? user.lastName : nil,
            displayName: user.displayName
        )
    }
}

extension UserResponse: @retroactive Content {}
extension UserResponse: @retroactive AsyncResponseEncodable {}
