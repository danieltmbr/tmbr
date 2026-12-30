@testable import Backend
import VaporTesting
import Testing
import Vapor

@Suite("Web — stylesheet and script links", .serialized)
struct AssetTagTests {

    @Test("Pages link to files with a version, and the link opens the file")
    func linksHaveVersion() async throws {
        try await withTestApp { app in
            var link: Substring?
            try await app.testing().test(.GET, "/posts") { res async in
                link = res.body.string.firstMatch(of: #/href="(\/Styles\/Shared\/main\.css\?v=[0-9a-f]{10})"/#)?.1
                #expect(res.body.string.contains(#/src="\/Scripts\/Shared\/filter\.js\?v=[0-9a-f]{10}"/#))
            }
            try await app.testing().test(.GET, String(try #require(link))) { res async in
                #expect(res.status == .ok)
                #expect(res.headers.contentType == .css)
            }
        }
    }

    @Test("The version changes with the file, and only then", arguments: [Environment.development, .production])
    func versionFollowsContents(environment: Environment) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let styles = directory.appendingPathComponent("Styles")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        func link(after contents: String) throws -> String {
            try contents.write(to: styles.appendingPathComponent("a.css"), atomically: true, encoding: .utf8)
            let tag = AssetTag(publicDirectory: directory.path + "/", environment: environment)
            return tag.link(to: "/Styles/a.css")
        }

        let first = try link(after: "a {}")
        #expect(first.hasPrefix("/Styles/a.css?v="))
        #expect(try link(after: "a {}") == first)
        #expect(try link(after: "b {}") != first)
    }

    @Test("In development a change shows without restarting the server")
    func developmentReadsFilesAgain() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.css")
        let tag = AssetTag(publicDirectory: directory.path + "/", environment: .development)

        try "a {}".write(to: file, atomically: true, encoding: .utf8)
        let first = tag.link(to: "/a.css")
        try "b {}".write(to: file, atomically: true, encoding: .utf8)
        #expect(tag.link(to: "/a.css") != first)
    }

    @Test("Every stylesheet and script link in the templates uses #asset and points to a file")
    func templatesUseAssetTag() async throws {
        try await withTestApp { app in
            let views = app.directory.viewsDirectory
            let templates = try #require(FileManager.default.enumerator(atPath: views))
                .compactMap { $0 as? String }
                .filter { $0.hasSuffix(".leaf") }
            var count = 0
            for template in templates {
                let source = try String(contentsOfFile: views + template, encoding: .utf8)
                #expect(!source.contains(#/(href|src)="\/(Styles|Scripts)\//#), "\(template) has a link without #asset")
                for match in source.matches(of: #/#asset\("\/([^"]+)"\)/#) {
                    count += 1
                    #expect(
                        FileManager.default.fileExists(atPath: app.directory.publicDirectory + match.1),
                        "\(template) links to \(match.1), which doesn't exist"
                    )
                }
            }
            #expect(count > 0)
        }
    }
}
