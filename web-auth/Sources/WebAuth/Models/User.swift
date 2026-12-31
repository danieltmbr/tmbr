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

    /// Public name chosen by the user, shown next to their comments.
    /// Optional because Apple only shares first/last name on the very first sign-in.
    @OptionalField(key: "display_name")
    public var displayName: String?
        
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
                firstName: firstName,
                lastName: lastName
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

    /// The name to show publicly: the chosen display name, or the first/last name Apple shared.
    /// `nil` when neither is available — the user must pick a display name before commenting.
    public var publicName: String? {
        if let displayName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !displayName.isEmpty {
            return displayName
        }
        return fullName
    }
}

extension User: ModelSessionAuthenticatable {}
