import Foundation
import Vapor

extension Request {
    /// Where `/signin?redirectReturn=…` leads after signing in, when it is a path on this site.
    public var redirectReturnDestination: String? {
        url.queryItems?.item(named: URLQueryItem.redirectReturnKey)?.value?.localPath
    }
}

extension URI {
    public var queryItems: [URLQueryItem]? {
        guard let query,
              let components = URLComponents(string: "/?\(query)"),
              let items = components.queryItems else {
            return nil
        }
        return items
    }
}

extension URLQueryItem {
    public static let redirectReturnKey = "redirectReturn"

    public static func redirectReturn(path: String) -> Self {
        URLQueryItem(name: Self.redirectReturnKey, value: path)
    }

    public static let clearDraftKey = "clearDraft"

    public static func clearDraft(key: String) -> Self {
        URLQueryItem(name: Self.clearDraftKey, value: key)
    }
}

extension [URLQueryItem] {
    public func item(named name: String) -> URLQueryItem? {
        first(where: { $0.name == name })
    }
}

extension String {
    /// The string when it is a path on this site, otherwise `nil`.
    ///
    /// Check every redirect target that comes from a request with this, so a link to this site
    /// can't send people to another one. Browsers read `//host` and `/\host` as another site, and
    /// drop tabs and line breaks before they look, so control characters are rejected too.
    public var localPath: String? {
        guard hasPrefix("/"),
              !hasPrefix("//"),
              !contains("\\"),
              !unicodeScalars.contains(where: { $0.properties.generalCategory == .control })
        else { return nil }
        return self
    }

    /// Appends a `clearDraft` query item pointing at the client's localStorage
    /// draft key, so the next page load can clear it once success is confirmed
    /// (see `Scripts/Shared/draft-clear.js`). No-op if `key` is nil or empty.
    public func addingClearDraft(_ key: String?) -> String {
        guard let key, !key.isEmpty, var components = URLComponents(string: self) else { return self }
        var items = components.queryItems ?? []
        items.append(.clearDraft(key: key))
        components.queryItems = items
        return components.string ?? self
    }
}
