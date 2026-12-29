import Foundation

public struct UserResponse: Codable, Sendable {

    public let id: UserID

    public let appleID: String

    public let email: String?

    public let firstName: String?

    public let lastName: String?

    /// Public name the user chose for their comments. `nil` until they pick one.
    public let displayName: String?

    public init(
        id: UserID,
        appleID: String,
        email: String?,
        firstName: String?,
        lastName: String?,
        displayName: String? = nil
    ) {
        self.id = id
        self.appleID = appleID
        self.email = email
        self.firstName = firstName
        self.lastName = lastName
        self.displayName = displayName
    }
}
