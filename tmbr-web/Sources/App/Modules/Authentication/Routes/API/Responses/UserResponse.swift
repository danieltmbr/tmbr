import Foundation
import TmbrCore
import WebAuth
import Vapor

extension UserResponse {

    init(user: User) {
        self.init(
            id: user.id!,
            firstName: user.firstName,
            lastName: user.lastName,
            displayName: user.displayName
        )
    }
}

extension UserResponse: @retroactive Content {}
extension UserResponse: @retroactive AsyncResponseEncodable {}
