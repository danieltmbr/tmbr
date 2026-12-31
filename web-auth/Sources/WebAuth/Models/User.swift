import Fluent
import Vapor
import Foundation
import TmbrCore

public final class User: Model, Authenticatable, @unchecked Sendable {
    
    public enum Role: String, Codable, Sendable {
        case admin
        case author
        case standard
    }
    
    public static let schema = "users"

    @Field(key: "apple_id")
    public var appleID: String

    /// Public name chosen by the user, shown next to their comments. `nil` until they choose one.
    @OptionalField(key: "display_name")
    public var displayName: String?

    /// When the user last replaced their display name with another one. `nil` while they keep their first.
    @OptionalField(key: "display_name_changed_at")
    public var displayNameChangedAt: Date?
        
    @Field(key: "email")
    public var email: String?
    
    @Field(key: "first_name")
    public var firstName: String?
    
    @ID(custom: "id", generatedBy: .database)
    public var id: Int?
    
    @Field(key: "last_name")
    public var lastName: String?
    
    @Field(key: "role")
    public var role: Role

    public init() { }

    public init(
        appleID: String,
        email: String?,
        firstName: String?,
        id: Int? = nil,
        lastName: String?,
        role: Role = .standard
    ) {
        self.id = id
        self.appleID = appleID
        self.email = email
        self.firstName = firstName
        self.lastName = lastName
        self.role = role
    }
    
    public static func findOrCreate(
        in database: any Database,
        appleID: String,
        email: String?,
        firstName: String?,
        lastName: String?
    ) async throws -> User {
        let user: User
        if let existingUser = try await find(appleID: appleID, in: database) {
            user = existingUser
        } else {
            user = User(
                appleID: appleID,
                email: email,
                firstName: firstName?.singleLineName(maximumLength: 100),
                lastName: lastName?.singleLineName(maximumLength: 100)
            )
            try await user.save(on: database)
        }
        return user
    }
    
    public static func find(
        appleID: String,
        in database: any Database
    ) async throws -> User? {
        try await User.query(on: database)
            .filter(\.$appleID == appleID)
            .first()
    }
}

extension User {

    /// The name that came with the account. Apple lets people edit it before they share it, so it proves nothing.
    /// `nil` when Apple gave none.
    public var fullName: String? {
        let fullName = [firstName, lastName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return fullName.isEmpty ? nil : fullName
    }

    /// The only name other people see. `nil` until the user picks a display name, which they must before commenting.
    public var publicName: String? {
        guard let displayName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !displayName.isEmpty
        else { return nil }
        return displayName
    }

    /// Whether the user writes for this site. It comes from the role, so nobody can claim it with a name.
    public var isSiteAuthor: Bool {
        role == .author || role == .admin
    }
}

extension String {

    /// The text as a name on one line: single spaces, and no control characters or marks that
    /// change the reading direction, which could disguise a name.
    public func singleLineName(maximumLength: Int? = nil) -> String {
        let name = components(separatedBy: .whitespacesAndNewlines)
            .map { word in
                String(String.UnicodeScalarView(word.unicodeScalars.filter {
                    $0.properties.generalCategory != .control && !$0.properties.isBidiControl
                }))
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return maximumLength.map { String(name.prefix($0)) } ?? name
    }
}

extension User: ModelSessionAuthenticatable {}
