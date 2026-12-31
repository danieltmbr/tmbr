import AsyncHTTPClient
import Foundation
import NIOCore
import NIOPosix
import Vapor

/// Loads addresses that people enter, without giving them access to the server's own network.
///
/// Every address, redirects included, has to be a public one on a standard port. The connection goes to
/// the exact IP address that was checked: resolving the name again could give a different answer.
/// Failures all look the same, so they don't reveal what the server can reach. The log has the details.
public struct PublicWebClient: Client {

    public typealias Resolve = @Sendable (_ host: String, _ port: Int) async throws -> SocketAddress

    public typealias Load = @Sendable (ClientRequest, SocketAddress) async throws -> ClientResponse

    struct Rejection: Error {
        let reason: String
    }

    public let eventLoop: EventLoop

    private let load: Load

    private let logger: Logger

    private let maximumRedirects = 5

    private let resolve: Resolve

    private let timeout: TimeAmount

    public init(
        eventLoop: EventLoop,
        logger: Logger,
        timeout: TimeAmount = .seconds(10),
        resolve: @escaping Resolve = Self.systemResolver,
        load: @escaping Load = PinnedLoader().callAsFunction
    ) {
        self.eventLoop = eventLoop
        self.load = load
        self.logger = logger
        self.resolve = resolve
        self.timeout = timeout
    }

    public func delegating(to eventLoop: EventLoop) -> Client {
        PublicWebClient(eventLoop: eventLoop, logger: logger, timeout: timeout, resolve: resolve, load: load)
    }

    public func logging(to logger: Logger) -> Client {
        PublicWebClient(eventLoop: eventLoop, logger: logger, timeout: timeout, resolve: resolve, load: load)
    }

    public func send(_ request: ClientRequest) -> EventLoopFuture<ClientResponse> {
        eventLoop.makeFutureWithTask {
            do {
                return try await follow(request)
            } catch {
                logger.warning("Loading an address failed", metadata: [
                    "url": "\(request.url)",
                    "error": "\(String(reflecting: error))"
                ])
                throw Abort(.badGateway, reason: "The address couldn't be loaded.")
            }
        }
    }

    // MARK: - Helpers

    private func follow(_ original: ClientRequest) async throws -> ClientResponse {
        let deadline = NIODeadline.now() + (original.timeout ?? timeout)
        guard var url = URL(string: original.url.string) else {
            throw Rejection(reason: "Not an address")
        }
        for _ in 0...maximumRedirects {
            let (target, address) = try await check(url)
            var request = original
            request.url = URI(string: target.absoluteString)
            request.timeout = deadline - .now()
            guard request.timeout! > .zero else { throw Rejection(reason: "Timed out") }

            let response = try await load(request, address)
            guard (300..<400).contains(response.status.code),
                  let location = response.headers.first(name: .location) else {
                if response.status != .ok {
                    logger.info("An address answered with \(response.status.code)", metadata: ["url": "\(target)"])
                }
                return response
            }
            guard let next = URL(string: location, relativeTo: target)?.absoluteURL else {
                throw Rejection(reason: "Redirect to an invalid address")
            }
            url = next
        }
        throw Rejection(reason: "Too many redirects")
    }

    /// The address in the form it will be requested, and the IP address to connect to.
    private func check(_ url: URL) async throws -> (URL, SocketAddress) {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true),
              let scheme = components.scheme?.lowercased(),
              let port = ["http": 80, "https": 443][scheme],
              components.port == nil || components.port == port,
              components.user == nil, components.password == nil else {
            throw Rejection(reason: "Only plain http and https addresses are allowed")
        }
        // The connection is tied to the checked IP address by host name, so the name must have one spelling.
        let name = (components.host ?? "").lowercased()
        let host = name.trimmingCharacters(in: ["[", "]"])
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-.:")
        guard !host.isEmpty, host.allSatisfy(allowed.contains) else {
            throw Rejection(reason: "Unsupported host name")
        }
        components.scheme = scheme
        components.host = name
        components.port = nil
        components.fragment = nil
        guard let target = components.url else {
            throw Rejection(reason: "Not an address")
        }
        let address = try await resolve(host, port)
        guard address.isPublic else {
            throw Rejection(reason: "\(host) is not on the public internet")
        }
        return (target, address)
    }

    /// Looking up a name blocks the thread, so it runs on the thread pool.
    public static let systemResolver: Resolve = { host, port in
        try await NIOThreadPool.singleton.runIfActive {
            try SocketAddress.makeAddressResolvingHost(host, port: port)
        }
    }
}

extension PublicWebClient {

    /// Sends one request to the given IP address, whatever its host name resolves to. Doesn't follow redirects.
    public struct PinnedLoader: Sendable {

        private let maximumSize: Int

        public init(maximumSize: Int = 10 * 1024 * 1024) {
            self.maximumSize = maximumSize
        }

        @Sendable
        public func callAsFunction(_ request: ClientRequest, address: SocketAddress) async throws -> ClientResponse {
            guard let host = URL(string: request.url.string)?.host, let ipAddress = address.ipAddress else {
                throw Rejection(reason: "Nothing to connect to")
            }
            var configuration = HTTPClient.Configuration(redirectConfiguration: .disallow)
            configuration.dnsOverride = [host: ipAddress]

            var outgoing = HTTPClientRequest(url: request.url.string)
            outgoing.method = request.method
            outgoing.headers = request.headers
            outgoing.body = request.body.map { .bytes($0) }

            return try await HTTPClient.withHTTPClient(configuration: configuration) { client in
                let response = try await client.execute(outgoing, timeout: request.timeout ?? .seconds(10))
                return ClientResponse(
                    status: response.status,
                    headers: response.headers,
                    // Sliced, so it starts at 0 like the bodies of Vapor's own client.
                    body: try await response.body.collect(upTo: maximumSize).slice()
                )
            }
        }
    }
}

extension Request {
    /// Use this instead of `client` for every address that comes from a person or from another site.
    public var publicWebClient: PublicWebClient {
        PublicWebClient(eventLoop: eventLoop, logger: logger)
    }
}

extension SocketAddress {

    /// Whether the address is on the public internet: not this machine, not a private network,
    /// and not one of the ranges reserved for special use.
    public var isPublic: Bool {
        switch self {
        case .v4(let address):
            let bytes = withUnsafeBytes(of: address.address.sin_addr) { [UInt8]($0) }
            let reserved: [(prefix: [UInt8], bits: Int)] = [
                ([0], 8), ([10], 8), ([100, 64], 10), ([127], 8), ([169, 254], 16), ([172, 16], 12),
                ([192, 0, 0], 24), ([192, 0, 2], 24), ([192, 88, 99], 24), ([192, 168], 16),
                ([198, 18], 15), ([198, 51, 100], 24), ([203, 0, 113], 24), ([224], 4), ([240], 4)
            ]
            return !reserved.contains { bytes.matches($0.prefix, bits: $0.bits) }
        case .v6(let address):
            let bytes = withUnsafeBytes(of: address.address.sin6_addr) { [UInt8]($0) }
            // Everything public is in 2000::/3. That leaves out IPv4 addresses written as IPv6 ones.
            let reserved: [(prefix: [UInt8], bits: Int)] = [
                ([0x20, 0x01, 0x00], 23), ([0x20, 0x01, 0x0D, 0xB8], 32), ([0x20, 0x02], 16), ([0x3F, 0xFF, 0x00], 20)
            ]
            return bytes.matches([0x20], bits: 3) && !reserved.contains { bytes.matches($0.prefix, bits: $0.bits) }
        case .unixDomainSocket:
            return false
        }
    }
}

private extension [UInt8] {
    func matches(_ prefix: [UInt8], bits: Int) -> Bool {
        prefix.indices.allSatisfy { index in
            let significant = Swift.min(8, Swift.max(0, bits - index * 8))
            let mask = UInt8(truncatingIfNeeded: 0xFF << (8 - significant))
            return self[index] & mask == prefix[index] & mask
        }
    }
}
