import Foundation
import WebCore
import WebAuth

extension Commands {
    var auth: Commands.Auth.Type { Commands.Auth.self }
}

extension Commands {
    struct Auth: CommandCollection, Sendable {

        /// Sets the signed-in user's public display name.
        let displayName: CommandFactory<String, User>

        init(displayName: CommandFactory<String, User> = .setDisplayName) {
            self.displayName = displayName
        }
    }
}
