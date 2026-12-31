import Vapor
import WebAuth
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

        // Without the cookie, someone could finish their own sign-in in another person's browser.
        // 403, not 401: a 401 leads back to the sign-in page without saying what went wrong.
        let rejection = Abort(.forbidden, reason: "This sign-in has expired. Please open the sign-in page and try again.")
        guard let returnedState = callbackData.state,
              let state = try? await req.jwt.verify(returnedState, as: StatePayload.self),
              state.n == req.cookies.signInNonce else {
            req.logger.warning("Sign-in callback doesn't match this browser")
            throw rejection
        }

        let appleIdentity = try await req.jwt.apple.verify(callbackData.id_token)
        guard state.matches(nonce: appleIdentity.nonce) else {
            req.logger.warning("Sign-in callback has a missing or wrong nonce")
            throw rejection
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
        
        let response = req.redirect(to: state.r?.localPath ?? "/")
        response.cookies[HTTPCookies.signInName] = .signedIn
        return response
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
}

