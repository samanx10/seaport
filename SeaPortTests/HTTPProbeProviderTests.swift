import XCTest
@testable import SeaPortCore

final class HTTPProbeProviderTests: XCTestCase {

    // MARK: - Probe target

    private func port(_ kind: ProtocolKind = .ipv4, port number: UInt16 = 3000, processName: String = "node") -> PortInfo {
        PortInfo(
            port: number, pid: 1, processName: processName, user: "u",
            protocolKind: kind, firstSeenAt: Date(timeIntervalSince1970: 0)
        )
    }

    // MARK: - Probe skipping

    func testShouldProbeSkipsNonHTTPEnginesOnly() {
        for name in ["postgres", "Postgres", "postmaster", "redis-server", "mysqld", "mariadbd", "mongod", "memcached"] {
            XCTAssertFalse(HTTPProbeProvider.shouldProbe(processName: name), "expected \(name) to be skipped")
        }
        for name in ["node", "python3", "elasticsearch", "couchdb", "clickhouse", "neo4j", "etcd"] {
            XCTAssertTrue(HTTPProbeProvider.shouldProbe(processName: name), "expected \(name) to be probed")
        }
    }

    func testSkippedProcessMakesNoRequest() async {
        let provider = HTTPProbeProvider(session: StubHTTPProtocol.session())

        let skipped = await provider.enrich(port(port: 54_321, processName: "postgres"))
        XCTAssertEqual(skipped, Enrichment())
        XCTAssertFalse(StubHTTPProtocol.requestedPorts.contains(54_321))

        let probed = await provider.enrich(port(port: 54_322, processName: "python3"))
        XCTAssertTrue(StubHTTPProtocol.requestedPorts.contains(54_322))
        XCTAssertEqual(probed.httpStatus, 200)
        XCTAssertEqual(probed.framework, .flask)
        XCTAssertNotNil(probed.httpLatencyMs)
    }

    func testProbeTargetsListeningAddressFamily() {
        XCTAssertEqual(HTTPProbeProvider.probeURL(for: port(.ipv4))?.absoluteString, "http://127.0.0.1:3000")
        XCTAssertEqual(HTTPProbeProvider.probeURL(for: port(.both))?.absoluteString, "http://127.0.0.1:3000")
        XCTAssertEqual(HTTPProbeProvider.probeURL(for: port(.ipv6))?.absoluteString, "http://[::1]:3000")
        XCTAssertEqual(HTTPProbeProvider.probeURL(for: port(.ipv6))?.host, "::1")
    }

    // MARK: - Framework detection

    func testDetectNextJs() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: nil, poweredBy: "next.js 14.2.5"), .nextjs)
    }

    func testDetectExpressIsCaseInsensitive() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: nil, poweredBy: "Express"), .express)
    }

    func testDetectDjangoFromWsgiserver() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "WSGIServer/0.2 CPython/3.11", poweredBy: nil), .django)
    }

    func testDetectFlaskFromWerkzeug() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "Werkzeug/2.3.7 Python/3.11", poweredBy: nil), .flask)
    }

    func testDetectCraFromWebpackDevServer() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "webpack-dev-server/4.15", poweredBy: nil), .cra)
    }

    func testDetectRailsFromPhusion() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "Phusion Passenger 6.0", poweredBy: nil), .rails)
    }

    func testDetectSpringFromApacheCoyote() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "Apache-Coyote/1.1", poweredBy: nil), .spring)
    }

    func testDetectRocket() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "Rocket", poweredBy: nil), .rustRocket)
    }

    func testDetectActix() {
        XCTAssertEqual(HTTPProbeProvider.detectFramework(server: "actix-web/4.4", poweredBy: nil), .rustActix)
    }

    func testUnknownServerReturnsNil() {
        XCTAssertNil(HTTPProbeProvider.detectFramework(server: "SomeUnknownServer/1.0", poweredBy: nil))
    }

    func testMissingHeadersReturnNil() {
        XCTAssertNil(HTTPProbeProvider.detectFramework(server: nil, poweredBy: nil))
    }
}

/// Answers every request in-process with a Werkzeug-style 200 and records
/// the requested ports, so probe behavior is testable without a network.
private final class StubHTTPProtocol: URLProtocol {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var ports: Set<Int> = []

    static var requestedPorts: Set<Int> { lock.withLock { ports } }

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubHTTPProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Server": "Werkzeug/3.0 Python/3.12"]
              )
        else { return }
        if let port = url.port {
            Self.lock.withLock { _ = Self.ports.insert(port) }
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
