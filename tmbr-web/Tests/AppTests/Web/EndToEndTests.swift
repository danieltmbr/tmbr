@testable import Backend
import Foundation
import Testing
import Vapor

/// Runs the browser tests in `Tests/E2E` against a real server. Start it with `scripts/e2e.sh`.
@Suite("End to end", .enabled(if: Environment.get("E2E") != nil, "Run with scripts/e2e.sh"))
struct EndToEndTests {

    @Test("Browser tests pass")
    func playwright() async throws {
        try await withTestApp { app in
            app.imageService = DefaultImageService(storage: InMemoryFileStorage())
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            try await app.server.start(address: .hostname("127.0.0.1", port: 0))
            let port = try #require(app.http.server.shared.localAddress?.port)
            let status: Int32
            do {
                status = try await runPlaywright(port: port, cookie: headers.first(name: .cookie) ?? "")
            } catch {
                await app.server.shutdown()
                throw error
            }
            await app.server.shutdown()
            #expect(status == 0, "See Playwright's output above")
        }
    }

    private func runPlaywright(port: Int, cookie: String) async throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["npx", "playwright", "test"]
            + (Environment.get("E2E_ARGUMENTS") ?? "").split(separator: " ").map(String.init)
        process.environment = ProcessInfo.processInfo.environment.merging([
            "E2E_BASE_URL": "http://localhost:\(port)",
            "E2E_COOKIE": cookie,
        ]) { $1 }
        return try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch { continuation.resume(throwing: error) }
        }
    }
}
