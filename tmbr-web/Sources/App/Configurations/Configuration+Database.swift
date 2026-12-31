import Fluent
import FluentPostgresDriver
import Vapor
import WebCore

extension Configuration where Self == CoreConfiguration {
    static var database: Self {
        CoreConfiguration { app in
            try app.databases.use(
                DatabaseConfigurationFactory(environment: app.environment),
                as: .psql
            )
            app.migrations.add(EnableUnaccent())
        }
    }
}

private extension DatabaseConfigurationFactory {
    enum ConfigurationError: Error {
        case missingEnvironmentVariable(String)
    }
    
    private static var development: DatabaseConfigurationFactory {
        get throws {
            guard let hostname = Environment.get("DATABASE_HOST") else {
                throw ConfigurationError.missingEnvironmentVariable("DATABASE_HOST")
            }
            guard let username = Environment.get("DATABASE_USERNAME") else {
                throw ConfigurationError.missingEnvironmentVariable("DATABASE_USERNAME")
            }
            guard let password = Environment.get("DATABASE_PASSWORD") else {
                throw ConfigurationError.missingEnvironmentVariable("DATABASE_PASSWORD")
            }
            guard let database = Environment.get("DATABASE_NAME") else  {
                throw ConfigurationError.missingEnvironmentVariable("DATABASE_NAME")
            }
            
            let port = Environment.get("DATABASE_PORT").flatMap(Int.init(_:)) ?? SQLPostgresConfiguration.ianaPortNumber
            
            let configuration = try SQLPostgresConfiguration(
                hostname: hostname,
                port: port,
                username: username,
                password: password,
                database: database,
                tls: .prefer(NIOSSLContext(configuration: .clientDefault))
            )
            return .postgres(configuration: configuration)
        }
    }
    
    private static var production: DatabaseConfigurationFactory {
        get throws {
            guard let databaseURL = Environment.get("DATABASE_URL").flatMap(URL.init(string:)) else {
                throw ConfigurationError.missingEnvironmentVariable("DATABASE_URL")
            }
            
            // Accepted risk: the connection is encrypted, but nothing proves that the server is Heroku's.
            // Heroku Postgres uses self-signed certificates unless its Enhanced Certificates feature is on:
            // https://devcenter.heroku.com/articles/heroku-postgres-enhanced-certificates
            // Turn it on and test the new DATABASE_URL first: with a wrong setting here the app doesn't start.
            var tlsConfig: TLSConfiguration = .makeClientConfiguration()
            tlsConfig.certificateVerification = .none
            
            var postgresConfig = try SQLPostgresConfiguration(url: databaseURL)
            postgresConfig.coreConfiguration.tls = try .require(NIOSSLContext(configuration: tlsConfig))
            
            return .postgres(configuration: postgresConfig)
        }
    }
    
    /// Tests never read `DATABASE_NAME` (the Xcode scheme points it at the dev database):
    /// they use `TEST_DATABASE_NAME`, default `tmbr_test`. Host and user default to a local Postgres.
    /// Create or reset it with `scripts/test-database.sh reset`.
    private static var testing: DatabaseConfigurationFactory {
        get throws {
            let database = Environment.get("TEST_DATABASE_NAME") ?? "tmbr_test"
            guard database != Environment.get("DATABASE_NAME") || database == "tmbr_test" else {
                throw ConfigurationError.missingEnvironmentVariable("TEST_DATABASE_NAME (must differ from DATABASE_NAME)")
            }
            let configuration = SQLPostgresConfiguration(
                hostname: Environment.get("DATABASE_HOST") ?? "localhost",
                port: Environment.get("DATABASE_PORT").flatMap(Int.init(_:)) ?? SQLPostgresConfiguration.ianaPortNumber,
                username: Environment.get("DATABASE_USERNAME") ?? "postgres",
                password: Environment.get("DATABASE_PASSWORD") ?? "",
                database: database,
                tls: .disable
            )
            return .postgres(configuration: configuration)
        }
    }

    init(environment: Environment) throws {
        switch environment {
        case .production:
            self = try .production
        case .testing:
            self = try .testing
        default:
            self = try .development
        }
    }
}
