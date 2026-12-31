import Foundation
import WebCore
import WebAuth

extension Commands {
    var auth: Commands.Auth.Type { Commands.Auth.self }
}

extension Commands {
    struct Auth: CommandCollection, Sendable {

        /// Deletes the signed-in user's own account.
        let deleteAccount: CommandFactory<DeleteAccountInput, Void>

        /// Sets the signed-in user's public display name.
        let displayName: CommandFactory<String, User>

        init(
            deleteAccount: CommandFactory<DeleteAccountInput, Void> = .deleteAccount,
            displayName: CommandFactory<String, User> = .setDisplayName
        ) {
            self.deleteAccount = deleteAccount
            self.displayName = displayName
        }
    }
}
