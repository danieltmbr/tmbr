import Foundation

/// A user as anyone may see them: embedded in public responses as the author or owner.
/// Account details don't belong here; a response that needs them should have its own type.
public struct UserResponse: Codable, Sendable {

    public let id: UserID

    public let firstName: String?

    public let lastName: String?

    /// Public name the user chose for their comments. `nil` until they pick one.
    public let displayName: String?

    public init(
        id: UserID,
        firstName: String?,
        lastName: String?,
        displayName: String? = nil
    ) {
        self.id = id
        self.firstName = firstName
        self.lastName = lastName
        self.displayName = displayName
    }
}
