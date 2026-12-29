import Foundation
import TmbrCore
import WebAuth
import Vapor

extension UserResponse {

    init(user: User) {
        self.init(
            id: user.id!,
            appleID: user.appleID,
            email: user.email,
            firstName: user.firstName,
            lastName: user.lastName,
            displayName: user.displayName
        )
    }
}

extension UserResponse: @retroactive Content {}
extension UserResponse: @retroactive AsyncResponseEncodable {}
