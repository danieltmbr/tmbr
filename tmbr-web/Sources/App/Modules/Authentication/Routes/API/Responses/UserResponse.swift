import Foundation
import TmbrCore
import WebAuth
import Vapor

extension UserResponse {

    /// Embedded in public responses as the author or owner, so the account's email and Apple ID
    /// are left out. `appleID` stays as an empty string because released apps require the key.
    init(user: User) {
        self.init(
            id: user.id!,
            appleID: "",
            email: nil,
            firstName: user.firstName,
            lastName: user.lastName,
            displayName: user.displayName
        )
    }
}

extension UserResponse: @retroactive Content {}
extension UserResponse: @retroactive AsyncResponseEncodable {}
