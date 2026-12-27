import XCTest
@testable import SeaPortCore

final class LibprocPortSourceTests: XCTestCase {

    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    // MARK: - Real sockets

    func testSnapshotFindsOwnIPv4Listener() async throws {
        let listener = try TestListener.ipv4Loopback()
        defer { close(listener.fd) }

        let ports = try await LibprocPortSource(fallback: nil).snapshot()

        let match = try XCTUnwrap(ports.first { $0.pid == getpid() && $0.port == listener.port })
        XCTAssertEqual(match.protocolKind, .ipv4)
        XCTAssertFalse(match.processName.isEmpty)
        XCTAssertFalse(match.user.isEmpty)
        XCTAssertNil(match.enrichment)
    }

    func testSnapshotFindsOwnIPv6OnlyListener() async throws {
        let listener = try TestListener.ipv6Loopback()
        defer { close(listener.fd) }

        let ports = try await LibprocPortSource(fallback: nil).snapshot()

        let match = try XCTUnwrap(ports.first { $0.pid == getpid() && $0.port == listener.port })
        XCTAssertEqual(match.protocolKind, .ipv6)
    }

    // MARK: - Protocol flags

    func testProtocolKindFromVflag() {
        XCTAssertEqual(LibprocPortSource.protocolKind(vflag: 0x1), .ipv4)
        XCTAssertEqual(LibprocPortSource.protocolKind(vflag: 0x2), .ipv6)
        XCTAssertEqual(LibprocPortSource.protocolKind(vflag: 0x3), .both)
        XCTAssertNil(LibprocPortSource.protocolKind(vflag: 0))
    }

    // MARK: - Merge (pure)

    func testMergeCombinesIPv4AndIPv6IntoBoth() {
        let ports = ListeningSocket.ports(
            from: [socket(port: 3000, kind: .ipv4), socket(port: 3000, kind: .ipv6)],
            now: fixedDate
        )

        XCTAssertEqual(ports.count, 1)
        XCTAssertEqual(ports[0].protocolKind, .both)
        XCTAssertEqual(ports[0].firstSeenAt, fixedDate)
    }

    func testMergeKeepsBothWhenLaterSocketIsSingleStack() {
        let ports = ListeningSocket.ports(
            from: [socket(port: 3000, kind: .both), socket(port: 3000, kind: .ipv4)],
            now: fixedDate
        )

        XCTAssertEqual(ports.map(\.protocolKind), [.both])
    }

    func testMergeCollapsesDuplicateSocketsOfSameKind() {
        let ports = ListeningSocket.ports(
            from: [socket(port: 3000, kind: .ipv4), socket(port: 3000, kind: .ipv4)],
            now: fixedDate
        )

        XCTAssertEqual(ports.map(\.protocolKind), [.ipv4])
    }

    func testMergeKeepsDistinctPidsAndPortsInOrder() {
        let ports = ListeningSocket.ports(
            from: [
                socket(pid: 1, port: 8080, kind: .ipv4),
                socket(pid: 2, port: 8080, kind: .ipv6),
                socket(pid: 1, port: 5173, kind: .ipv6),
            ],
            now: fixedDate
        )

        XCTAssertEqual(ports.map(\.id), ["1-8080-ipv4", "2-8080-ipv6", "1-5173-ipv6"])
    }

    private func socket(pid: Int32 = 42, port: UInt16, kind: ProtocolKind) -> ListeningSocket {
        ListeningSocket(pid: pid, port: port, processName: "node", user: "me", protocolKind: kind)
    }
}

private struct TestListener {
    struct SocketError: Error {
        let step: String
        let code: Int32
    }

    let fd: Int32
    let port: UInt16

    static func ipv4Loopback() throws -> TestListener {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = INADDR_LOOPBACK.bigEndian
        return try listen(family: AF_INET, address: address) { UInt16(bigEndian: $0.sin_port) }
    }

    static func ipv6Loopback() throws -> TestListener {
        var address = sockaddr_in6()
        address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
        address.sin6_family = sa_family_t(AF_INET6)
        address.sin6_addr = in6addr_loopback
        return try listen(family: AF_INET6, address: address, v6Only: true) { UInt16(bigEndian: $0.sin6_port) }
    }

    private static func listen<Address>(
        family: Int32,
        address: Address,
        v6Only: Bool = false,
        port: (Address) -> UInt16
    ) throws -> TestListener {
        let fd = socket(family, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else { throw SocketError(step: "socket", code: errno) }
        do {
            if v6Only {
                var on: Int32 = 1
                guard setsockopt(fd, IPPROTO_IPV6, IPV6_V6ONLY, &on, socklen_t(MemoryLayout<Int32>.size)) == 0 else {
                    throw SocketError(step: "setsockopt", code: errno)
                }
            }
            var bound = address
            var length = socklen_t(MemoryLayout<Address>.size)
            try withUnsafeMutablePointer(to: &bound) { pointer in
                try pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { raw in
                    guard bind(fd, raw, length) == 0 else { throw SocketError(step: "bind", code: errno) }
                    guard Darwin.listen(fd, 1) == 0 else { throw SocketError(step: "listen", code: errno) }
                    guard getsockname(fd, raw, &length) == 0 else { throw SocketError(step: "getsockname", code: errno) }
                }
            }
            return TestListener(fd: fd, port: port(bound))
        } catch {
            close(fd)
            throw error
        }
    }
}
