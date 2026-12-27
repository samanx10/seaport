import Foundation

/// Parses the field-mode output of the lsof fallback source:
///
///     /usr/sbin/lsof -iTCP -sTCP:LISTEN -nP -F pcLftPn
///
/// Each line starts with a field identifier:
///
/// - `p` pid, starts a new process record
/// - `c` command name
/// - `L` login/user
/// - `f` file descriptor, starts a new file record within the process
/// - `t` type (IPv4 / IPv6)
/// - `P` protocol (TCP expected)
/// - `n` name (address:port)
///
/// Pure function. No I/O. All temporal data (`firstSeenAt`) comes from
/// the `now` parameter so tests stay deterministic.
public enum LsofParser {

    public static func parse(_ input: String, now: Date) -> [PortInfo] {
        var sockets: [ListeningSocket] = []

        var curPid: Int32?
        var curCommand: String?
        var curUser: String?

        var inFile = false
        var fileType: String?
        var fileProto: String?
        var fileName: String?

        func emitCurrentFile() {
            defer {
                inFile = false
                fileType = nil
                fileProto = nil
                fileName = nil
            }
            guard inFile,
                  let pid = curPid,
                  let cmd = curCommand,
                  let user = curUser,
                  let proto = fileProto, proto == "TCP",
                  let type = fileType,
                  let name = fileName,
                  let port = extractPort(from: name)
            else { return }

            let kind: ProtocolKind
            switch type {
            case "IPv4": kind = .ipv4
            case "IPv6": kind = .ipv6
            default: return
            }
            sockets.append(ListeningSocket(pid: pid, port: port, processName: cmd, user: user, protocolKind: kind))
        }

        for rawLine in input.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            guard let first = line.first else { continue }
            let value = String(line.dropFirst())

            switch first {
            case "p":
                emitCurrentFile()
                curPid = Int32(value)
                curCommand = nil
                curUser = nil
            case "c":
                curCommand = value
            case "L":
                curUser = value
            case "f":
                emitCurrentFile()
                inFile = true
            case "t":
                fileType = value
            case "P":
                fileProto = value
            case "n":
                fileName = value
            default:
                break
            }
        }
        emitCurrentFile()

        return ListeningSocket.ports(from: sockets, now: now)
    }

    /// Extract the port from an lsof name like `*:3000`, `127.0.0.1:8080`,
    /// `[::1]:5173`, `[::]:22`, or `[fe80::1%en0]:3000`.
    ///
    /// Strategy: port is always the digits after the *last* `:`. Works
    /// because IPv6 addresses appear inside `[...]` in lsof output, so
    /// the last colon is unambiguous.
    static func extractPort(from name: String) -> UInt16? {
        guard let colonIdx = name.lastIndex(of: ":") else { return nil }
        let portSub = name[name.index(after: colonIdx)...]
        return UInt16(portSub)
    }
}
