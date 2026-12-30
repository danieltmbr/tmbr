import Vapor
import WebCore
import TmbrCore

extension HeadMetadata {

    /// `nil` for private items. Notes are never part of it, as they have an access level of their own.
    init?(item: some Previewable, title: String, subtitle: String?, route: String) throws {
        guard item.access == .public else { return nil }
        try self.init(title: title, subtitle: subtitle, path: "/\(route)/\(try item.requireID())")
    }

    /// `nil` for private items.
    init?(preview: Preview) throws {
        guard preview.parentAccess == .public else { return nil }
        // Songs, books etc. answer here too, but their own page is the official one.
        let path = if let parentID = preview.parentID, let route = preview.catalogueCategory?.route {
            "/\(route)/\(parentID)"
        } else {
            "/catalogue/item/\(try preview.requireID())"
        }
        try self.init(title: preview.primaryInfo, subtitle: preview.secondaryInfo, path: path)
    }

    /// A list or other section of the site.
    static func section(_ title: String, description: String, path: String) throws -> Self {
        try Self(title: title, description: description, path: path, siteURL: Environment.webApp.startURL)
    }

    private init(title: String, subtitle: String?, path: String) throws {
        try self.init(
            title: title,
            description: subtitle?.nonBlank.map { "\(title) – \($0)" },
            path: path,
            siteURL: Environment.webApp.startURL
        )
    }
}
