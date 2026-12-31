import Vapor
import WebAuth
import Crypto
import JWT
import Foundation
import WebCore


struct AuthWebController: RouteCollection {
    
    func boot(routes: RoutesBuilder) throws {
        routes.get("signin", page: .signIn)
        routes.post("apple", "auth", use: signIn)

        routes.get("profile", page: .profile)
        routes.post("profile", "display-name", use: setDisplayName)
        routes.post("profile", "delete", use: deleteAccount)

        routes.get("signout") { $0.redirect(to: "/profile") }
        routes.post("signout", use: signOut)
    }
    
    @Sendable
    private func signIn(_ req: Request) async throws -> Response {
        let callbackData = try req.content.decode(AppleWebCallbackData.self)
        let appleIdentity = try await req.jwt.apple.verify(callbackData.id_token)
        
        guard let returnedState = callbackData.state else {
            throw Abort(.unauthorized, reason: "Missing state")
        }
        // Verify the JWT state using the application's configured signers.
        let statePayload: StatePayload = try await req.jwt.verify(returnedState, as: StatePayload.self)
        
        // If Apple provided a nonce in the id_token, verify it matches the state payload's nonce.
        if let tokenNonce = appleIdentity.nonce {
            let provided = statePayload.n
            let hashedProvided = sha256Hex(provided)
            guard tokenNonce == hashedProvided || tokenNonce == provided else {
                throw Abort(.unauthorized, reason: "Invalid nonce")
            }
        }
        
        let user = try await User.findOrCreate(
            in: req.db,
            appleID: appleIdentity.subject.value,
            email: appleIdentity.email,
            firstName: callbackData.user?.name?.firstName,
            lastName: callbackData.user?.name?.lastName
        )
        
        req.auth.login(user)
        req.session.authenticate(user)
        
        defer { req.redirectReturnDestination = nil }
        return req.redirect(to: req.redirectReturnDestination?.localPath ?? "/")
    }
    
    @Sendable
    private func setDisplayName(_ req: Request) async throws -> Response {
        struct DisplayNameForm: Content {
            let _csrf: String?
            let displayName: String
        }
        let form = try req.content.decode(DisplayNameForm.self)
        try verify(form._csrf, on: req)
        do {
            _ = try await req.commands.auth.displayName(form.displayName)
        } catch {
            req.session.data[ProfileViewModel.errorKey] = message(for: error)
            req.session.data[ProfileViewModel.draftKey] = form.displayName
        }
        return req.redirect(to: "/profile")
    }

    @Sendable
    private func signOut(_ req: Request) async throws -> Page.Redirect {
        let redirect = Page.Redirect(destination: "/")
        guard req.auth.has(User.self) else { return redirect }
        struct SignOutForm: Content { let _csrf: String? }
        try verify(try? req.content.decode(SignOutForm.self)._csrf, on: req)
        req.session.data[ProfileViewModel.csrfKey] = nil
        req.auth.logout(User.self)
        req.session.unauthenticate(User.self)
        return redirect
    }

    @Sendable
    private func deleteAccount(_ req: Request) async throws -> Page.Redirect {
        struct DeleteAccountForm: Content { let comments: DeleteAccountInput.Comments }
        try verify(try? req.content.get(at: "_csrf"), on: req)
        // Both can't be undone, so there is no default: the form has to say what happens to the comments.
        let form = try req.content.decode(DeleteAccountForm.self)
        try await req.commands.auth.deleteAccount(DeleteAccountInput(comments: form.comments))
        req.auth.logout(User.self)
        req.session.destroy()
        return Page.Redirect(destination: "/")
    }

    // MARK: - Helpers

    private func verify(_ token: String?, on req: Request) throws {
        guard let token, token == req.session.data[ProfileViewModel.csrfKey] else {
            throw Abort(.forbidden, reason: "Invalid form token. Please reload the page and try again.")
        }
    }

    private func message(for error: Error) -> String {
        guard let abort = error as? AbortError, abort.status == .badRequest else {
            return "Something went wrong. Please try again."
        }
        return abort.reason
    }

    private func sha256Hex(_ string: String) -> String {
        let data = Data(string.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

