@testable import Backend
import VaporTesting
import Testing
import Foundation
import NIOCore
import NIOPosix
import Vapor
import WebCore

@Suite("Web — loading addresses people enter", .serialized)
struct PublicWebClientTests {

    /// Answers like the web would, and keeps what was requested.
    private actor Web {
        private(set) var requests: [(url: String, address: String?)] = []
        private let redirects: [String: String]

        init(redirects: [String: String] = [:]) {
            self.redirects = redirects
        }

        func load(_ request: ClientRequest, _ address: SocketAddress) -> ClientResponse {
            requests.append((request.url.string, address.ipAddress))
            if let location = redirects[request.url.string] {
                return ClientResponse(status: .found, headers: ["Location": location])
            }
            return ClientResponse(status: .ok)
        }
    }

    private func client(_ web: Web, names: [String: String] = [:]) -> PublicWebClient {
        PublicWebClient(
            eventLoop: MultiThreadedEventLoopGroup.singleton.next(),
            logger: Logger(label: "test"),
            resolve: { host, port in
                guard let address = names[host] else { return try await PublicWebClient.systemResolver(host, port) }
                return try SocketAddress(ipAddress: address, port: port)
            },
            load: { await web.load($0, $1) }
        )
    }

    @Test("Private and unusual addresses are never requested", arguments: [
        "http://127.0.0.1/", "http://2130706433/", "http://0x7f.1/", "http://localhost/", "http://0.0.0.0/",
        "http://169.254.169.254/latest/meta-data", "http://10.0.0.1/", "http://172.31.0.1/", "http://192.168.1.1/",
        "http://100.64.0.1/", "http://224.0.0.1/", "http://[::1]/", "http://[::ffff:127.0.0.1]/", "http://[fd00::1]/",
        "http://[fe80::1]/", "http://[64:ff9b::7f00:1]/",
        "http://internal.example/", "http://INTERNAL.example/",
        "http://public.example:8080/", "https://public.example:80/", "ftp://public.example/", "file:///etc/passwd",
        "http://user:password@public.example/", "public.example", ""
    ])
    func rejectedAddresses(address: String) async throws {
        let web = Web()
        let client = client(web, names: ["internal.example": "10.0.0.1", "public.example": "93.184.215.14"])
        await #expect(throws: Abort.self) { try await client.get(URI(string: address)) }
        #expect(await web.requests.isEmpty)
    }

    @Test("Public addresses are requested at the IP address that was checked", arguments: [
        ("https://Public.example/a?b=c%20d#e", "https://public.example/a?b=c%20d", "93.184.215.14"),
        ("http://public.example:80/", "http://public.example/", "93.184.215.14"),
        ("https://six.example/", "https://six.example/", "2606:2800:21f:cb07:6820:80da:af6b:8b2c")
    ])
    func publicAddresses(address: String, requested: String, ipAddress: String) async throws {
        let web = Web()
        let client = client(web, names: ["public.example": "93.184.215.14", "six.example": "2606:2800:21f:cb07:6820:80da:af6b:8b2c"])
        #expect(try await client.get(URI(string: address)).status == .ok)
        let requests = await web.requests
        #expect(requests.map(\.url) == [requested])
        #expect(requests.first?.address == ipAddress)
    }

    @Test("Every redirect is checked")
    func redirects() async throws {
        let names = ["public.example": "93.184.215.14", "internal.example": "10.0.0.1"]
        for target in ["http://internal.example/", "http://127.0.0.1/", "//internal.example/", "ftp://public.example/"] {
            let web = Web(redirects: ["https://public.example/": target])
            let client = client(web, names: names)
            await #expect(throws: Abort.self) { try await client.get("https://public.example/") }
            #expect(await web.requests.count == 1, "\(target)")
        }
        let web = Web(redirects: ["https://public.example/": "/next"])
        #expect(try await client(web, names: names).get("https://public.example/").status == .ok)
        #expect(await web.requests.last?.url == "https://public.example/next")

        let endless = Web(redirects: ["https://public.example/": "/"])
        await #expect(throws: Abort.self) { try await client(endless, names: names).get("https://public.example/") }
        #expect(await endless.requests.count == 6)
    }

    @Test("The connection goes to the given IP address, and large answers are cut off")
    func pinnedLoader() async throws {
        let app = try await Application.make(.testing)
        app.get("host") { $0.headers.first(name: .host) ?? "" }
        app.get("redirect") { $0.redirect(to: "/host") }
        do {
            try await app.server.start(address: .hostname("127.0.0.1", port: 0))
            let port = try #require(app.http.server.shared.localAddress?.port)
            let address = try SocketAddress(ipAddress: "127.0.0.1", port: port)
            func load(_ path: String, maximumSize: Int = 100) async throws -> ClientResponse {
                let request = ClientRequest(url: URI(string: "http://name.invalid:\(port)/\(path)"))
                return try await PublicWebClient.PinnedLoader(maximumSize: maximumSize)(request, address: address)
            }
            let response = try await load("host")
            #expect(response.body.map { String(buffer: $0) } == "name.invalid:\(port)")
            #expect(response.body?.readerIndex == 0)
            #expect(try await load("redirect").status == .seeOther)
            await #expect(throws: (any Error).self) { try await load("host", maximumSize: 3) }
            await app.server.shutdown()
        } catch {
            try await app.asyncShutdown()
            throw error
        }
        try await app.asyncShutdown()
    }

    @Test("Only authors can look up an address, and a private one doesn't say why it failed")
    func routes() async throws {
        try await withTestApp { app in
            let (_, reader) = try await makeTestUser(on: app)
            let (_, author) = try await makeTestUser(role: .author, on: app)
            let path = "/catalogue/new/metadata?url=http://127.0.0.1/"
            try await app.testing().test(.GET, path, headers: reader) { res async in
                #expect(res.status == .forbidden)
            }
            try await app.testing().test(.GET, path, headers: author) { res async in
                #expect(res.status == .badGateway)
                #expect(!res.body.string.contains("127.0.0.1"))
            }
            app.imageService = DefaultImageService(storage: InMemoryFileStorage())
            try await app.testing().test(.POST, "/api/gallery/images/from-url", headers: author, beforeRequest: { req in
                try req.content.encode(ImageURLPayload(url: "http://127.0.0.1/a.png", alt: nil))
            }) { res async in
                #expect(res.status == .badGateway)
            }
        }
    }
}
