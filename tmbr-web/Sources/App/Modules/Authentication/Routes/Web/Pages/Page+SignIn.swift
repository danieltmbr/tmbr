import Vapor
import WebCore
import JWT
import WebAuth

struct SignInViewModel: Encodable {
    
    private let clientId: String
    
    private let scope: String = "name email"
    
    private let redirectUrl: String
    
    private let state: String?
    
    let nonce: String?
    
    private let popup: Bool = false
    
    init(
        clientId: String,
        redirectUrl: String,
        state: String? = nil,
        nonce: String? = nil
    ) {
        self.clientId = clientId
        self.redirectUrl = redirectUrl
        self.state = state
        self.nonce = nonce
    }
    
    static func withNonce(
        date: Date = .now,
        returnPath: String?,
        signedBy sign: @escaping (StatePayload) async throws -> String
    ) async rethrows -> SignInViewModel {
        let nonce = [UInt8].random(count: 16).hex
        let payload = StatePayload(
            n: nonce,
            r: returnPath,
            iat: .init(value: date),
            exp: .init(value: date.addingTimeInterval(StatePayload.lifetime))
        )
        let state = try await sign(payload)
        return SignInViewModel(
            clientId: Environment.signIn.appID,
            redirectUrl: Environment.signIn.redirectUrl,
            state: state,
            nonce: nonce
        )
    }
}


extension Template where Model == SignInViewModel {
    static let signIn = Template(name: "Authentication/signin")
}

extension Page {
    
    static var signIn: Self {
        Page { request in
            guard !request.auth.has(User.self) else {
                return request.redirect(to: request.redirectReturnDestination ?? "/")
            }
            let model = try await SignInViewModel.withNonce(
                returnPath: request.redirectReturnDestination,
                signedBy: request.jwt.signState
            )
            let view = try await Template.signIn.render(model, with: request.view)
            let response = try await view.encodeResponse(for: request)
            response.cookies[HTTPCookies.signInName] = model.nonce.map(HTTPCookies.Value.signIn)
            return response
        }
    }
}

private extension Request.JWT {
    func signState(payload: StatePayload) async throws -> String {
        try await sign(payload)
    }
}
