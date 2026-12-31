@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth
import SQLKit

// MARK: - App lifecycle

/// Boots the app in .testing mode against the test database (`TEST_DATABASE_NAME`, default `tmbr_test`).
///
/// - Applies only migrations the database doesn't have yet (the snapshot from `scripts/test-database.sh`
///   already contains the history), and never reverts them: reverting the whole history doesn't work.
/// - Empties every data table before the test, keeping seed tables, so each test starts clean.
/// - DB tests run one at a time, even across suites, because they share one database.
func withTestApp(_ test: (Application) async throws -> ()) async throws {
    await TestDatabaseLock.shared.acquire()
    let app: Application
    do {
        app = try await Application.make(.testing)
    } catch {
        await TestDatabaseLock.shared.release()
        throw error
    }
    do {
        try await configure(app)
        registerTestOnlyRoutes(app)
        try await app.autoMigrate()
        try await emptyDataTables(on: app.db)
        try await test(app)
    } catch {
        try? await app.asyncShutdown()
        await TestDatabaseLock.shared.release()
        throw error
    }
    try await app.asyncShutdown()
    await TestDatabaseLock.shared.release()
}

/// Tables whose rows come from migrations (seeds) rather than from tests.
private let seedTables = ["_fluent_migrations", "_fluent_enums", "catalogue_categories"]

private func emptyDataTables(on database: Database) async throws {
    guard let sql = database as? SQLDatabase else { return }
    let excluded = seedTables.map { "'\($0)'" }.joined(separator: ", ")
    try await sql.raw("""
        DO $$
        DECLARE tables text;
        BEGIN
            SELECT string_agg(format('%I', tablename), ', ') INTO tables
            FROM pg_tables
            WHERE schemaname = 'public' AND tablename NOT IN (\(unsafeRaw: excluded));
            IF tables IS NOT NULL THEN
                EXECUTE 'TRUNCATE TABLE ' || tables || ' RESTART IDENTITY CASCADE';
            END IF;
        END $$;
        """).run()
}

/// Serializes tests that use the shared test database.
actor TestDatabaseLock {

    static let shared = TestDatabaseLock()

    private var isHeld = false

    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        guard isHeld else {
            isHeld = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty {
            isHeld = false
        } else {
            waiters.removeFirst().resume()
        }
    }
}

/// Boots the app, creates an authenticated user, and passes a ready-to-use Cookie header.
func withAuthenticatedApp(
    role: User.Role = .standard,
    _ test: (Application, HTTPHeaders) async throws -> ()
) async throws {
    try await withTestApp { app in
        let (_, headers) = try await makeTestUser(role: role, on: app)
        try await test(app, headers)
    }
}

// MARK: - Test user helpers

@discardableResult
func makeTestUser(
    role: User.Role = .standard,
    firstName: String? = "Test",
    lastName: String? = "User",
    displayName: String? = "Test Reader",
    on app: Application
) async throws -> (User, HTTPHeaders) {
    let user = User(
        appleID: "test-apple-\(UUID().uuidString)",
        email: "test@example.com",
        firstName: firstName,
        lastName: lastName,
        role: role
    )
    user.displayName = displayName
    try await user.save(on: app.db)
    return (user, try await sessionHeaders(for: user, on: app))
}

/// Signs `user` in on a new session, like another browser would.
func sessionHeaders(for user: User, on app: Application) async throws -> HTTPHeaders {
    var cookieHeader = ""
    try await app.testing().test(
        .POST, "/__test/login",
        beforeRequest: { req in
            struct LoginPayload: Content { let userID: Int }
            guard let id = user.id else { throw Abort(.internalServerError) }
            try req.content.encode(LoginPayload(userID: id))
        },
        afterResponse: { res async in
            // Extract just "vapor_session=<value>" from the full Set-Cookie header
            if let setCookie = res.headers.first(name: "Set-Cookie"),
               let cookiePart = setCookie.components(separatedBy: ";").first {
                cookieHeader = cookiePart
            }
        }
    )

    var headers = HTTPHeaders()
    if !cookieHeader.isEmpty {
        headers.add(name: "Cookie", value: cookieHeader)
        // Browsers add this to every request; writes are rejected without it.
        headers.add(name: "Sec-Fetch-Site", value: "same-origin")
    }
    return headers
}

// MARK: - Test-only routes

/// Registers a `POST /__test/login` endpoint that is only available in the `.testing` environment.
/// This bypasses Apple Sign In so tests can create authenticated sessions directly.
private func registerTestOnlyRoutes(_ app: Application) {
    guard app.environment == .testing else { return }
    app.post("__test", "login") { req async throws -> Response in
        struct LoginPayload: Content { let userID: Int }
        let payload = try req.content.decode(LoginPayload.self)
        guard let user = try await User.find(payload.userID, on: req.db) else {
            throw Abort(.notFound)
        }
        req.auth.login(user)
        req.session.authenticate(user)
        return Response(status: .ok)
    }
}

/// The token every form on the profile page carries. Opening the page puts it into the session.
func profileToken(as headers: HTTPHeaders, app: Application) async throws -> String {
    var body = ""
    try await app.testing().test(.GET, "/profile", headers: headers) { res async in
        body = res.body.string
    }
    let start = try #require(body.range(of: "name=\"_csrf\" value=\"")).upperBound
    return String(body[start...].prefix { $0 != "\"" })
}
