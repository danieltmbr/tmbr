import Crypto
import Foundation
import Vapor
import Leaf

/// Links to a stylesheet or script with a version made from the file's contents:
/// `#asset("/Styles/Shared/main.css")` → `/Styles/Shared/main.css?v=1a2b3c4d5e`.
///
/// Browsers and Cloudflare keep these files for hours. When a file changes so does its address,
/// so a new page never runs with an old stylesheet or script.
struct AssetTag: LeafTag {

    private let publicDirectory: String

    /// Versions by path. Empty in development, where files change while the server runs.
    private var versions: [String: String] = [:]

    init(publicDirectory: String, environment: Environment) {
        self.publicDirectory = publicDirectory
        guard environment != .development else { return }

        for folder in ["Styles", "Scripts"] {
            for file in FileManager.default.subpaths(atPath: publicDirectory + folder) ?? [] {
                let path = "/\(folder)/\(file)"
                versions[path] = version(of: path)
            }
        }
    }

    func render(_ context: LeafContext) throws -> LeafData {
        guard let path = context.parameters.first?.string else {
            throw Abort(.internalServerError, reason: "#asset needs the path of a file in Public")
        }
        return .string(link(to: path))
    }

    func link(to path: String) -> String {
        guard let version = versions[path] ?? version(of: path) else {
            return path
        }
        return "\(path)?v=\(version)"
    }

    private func version(of path: String) -> String? {
        guard let contents = FileManager.default.contents(atPath: publicDirectory + path.dropFirst()) else {
            return nil
        }
        return String(SHA256.hash(data: contents).hex.prefix(10))
    }
}
