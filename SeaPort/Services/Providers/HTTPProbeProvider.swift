import Foundation

/// Sends one HEAD request to the port on loopback and infers the framework
/// from response headers. Non-HTTP services fail or time out quietly and
/// get no HTTP fields, which is correct.
public struct HTTPProbeProvider: EnrichmentProvider {
    /// Engines that only speak their own wire protocol. Probing them wastes
    /// a connection attempt and makes some (Postgres) log a protocol error.
    /// HTTP-speaking engines such as Elasticsearch or CouchDB stay probed.
    static let nonHTTPProcessNames: Set<String> = [
        "postgres", "postgresql", "postmaster",
        "redis-server", "redis", "valkey-server",
        "mysqld", "mariadbd", "mysql",
        "mongod", "mongos",
        "memcached",
    ]

    private let session: URLSession

    public init(timeout: TimeInterval = 0.8) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        self.init(session: URLSession(configuration: config))
    }

    init(session: URLSession) {
        self.session = session
    }

    static func shouldProbe(processName: String) -> Bool {
        !nonHTTPProcessNames.contains(processName.lowercased())
    }

    public func enrich(_ port: PortInfo) async -> Enrichment {
        guard Self.shouldProbe(processName: port.processName),
              let url = Self.probeURL(for: port)
        else { return Enrichment() }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.setValue("SeaPort/0.1 (localhost probe)", forHTTPHeaderField: "User-Agent")

        let clock = ContinuousClock()
        let start = clock.now
        guard let http = try? await session.data(for: request).1 as? HTTPURLResponse
        else { return Enrichment() }
        let latency = start.duration(to: clock.now)

        return Enrichment(
            framework: Self.detectFramework(
                server: http.value(forHTTPHeaderField: "Server"),
                poweredBy: http.value(forHTTPHeaderField: "X-Powered-By")
            ),
            httpStatus: http.statusCode,
            httpLatencyMs: Int(latency / .milliseconds(1))
        )
    }

    /// Targets the address family the port listens on, so an IPv4-only
    /// server never costs a failed `::1` attempt via `localhost`.
    static func probeURL(for port: PortInfo) -> URL? {
        let host = port.protocolKind == .ipv6 ? "[::1]" : "127.0.0.1"
        return URL(string: "http://\(host):\(port.port)")
    }

    /// `nil` (not `.unknown`) when unrecognized, so the row falls back to
    /// the project or process name without claiming false certainty.
    static func detectFramework(server: String?, poweredBy: String?) -> FrameworkHint? {
        let server = server?.lowercased() ?? ""
        let poweredBy = poweredBy?.lowercased() ?? ""

        if poweredBy.contains("next") { return .nextjs }
        if poweredBy.contains("express") { return .express }
        if server.contains("wsgiserver") { return .django }
        if server.contains("werkzeug") { return .flask }
        if server.contains("webpack-dev-server") { return .cra }
        if server.contains("rocket") { return .rustRocket }
        if server.contains("actix") { return .rustActix }
        if server.contains("apache-coyote") || server.contains("tomcat") { return .spring }
        if server.contains("phusion passenger") || poweredBy.contains("rails") { return .rails }
        if server.contains("vite") { return .vite }
        // Go's stdlib sends no Server header, so it can't be detected.
        return nil
    }
}
