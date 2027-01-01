// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/ServerEndpoint.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - safe parsing of the address of the server, and the two addresses of an installation (at home and away).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public struct ServerEndpoint: Equatable, Sendable {
    public let origin: String

    /// Builds the origin typed by an operator: a host (with or without http:// or https://) and a port.
    public static func fromHostAndPort(_ hostInput: String, _ portInput: String) -> ServerEndpoint? {
        let source = hostInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let scheme = source.lowercased().hasPrefix("https://") ? "https" : "http"
        let host = hostOf(source)
        // only plain digits are a port (Int() also takes a sign)
        let portText = portInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let port = portNumber(portText) else { return nil }
        // a port written with the address has to be the one of the port field: another one is never replaced in silence
        let after = authorityOf(source).dropFirst(host.count)
        if !after.isEmpty && after != ":" && (after.first != ":" || portNumber(String(after.dropFirst())) != port) { return nil }
        return parse("\(scheme)://\(host):\(port)")
    }

    private static func portNumber(_ text: String) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ $0 >= "0" && $0 <= "9" }), let port = Int(text), (1...65535).contains(port) else { return nil }
        return port
    }

    /// What is between the scheme and the first slash: the host and, when it was written, the port.
    private static func authorityOf(_ source: String) -> String {
        var text = source
        for prefix in ["http://", "https://"] where text.lowercased().hasPrefix(prefix) { text = String(text.dropFirst(prefix.count)); break }
        return String(text.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
    }

    private static func hostOf(_ source: String) -> String {
        let text = authorityOf(source)
        // the colons of a bracketed IPv6 address are part of it: a port comes after the closing bracket
        if text.hasPrefix("[") { return text.firstIndex(of: "]").map { String(text[...$0]) } ?? "" }
        return String(text.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
    }

    /// What the two fields of the entry screen show for a saved address. The scheme is written when it is https, so the field still says how the password travels.
    public static func entryFields(_ origin: String) -> (host: String, port: String) {
        if origin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return ("", "18200") }
        let secure = origin.lowercased().hasPrefix("https://")
        var rest = origin
        if let scheme = rest.range(of: "://") { rest = String(rest[scheme.upperBound...]) }
        var host = rest
        var port = secure ? "443" : "80"
        if let colon = rest.lastIndex(of: ":") {
            let digits = String(rest[rest.index(after: colon)...])
            if !digits.isEmpty && digits.allSatisfy({ $0 >= "0" && $0 <= "9" }) { host = String(rest[..<colon]); port = digits }
        }
        return (secure ? "https://\(host)" : host, port)
    }

    /// Where the password goes: the saved address only while the fields still show it, else the address they name. Nil when they name none, and then nothing is sent:
    /// never a fall back to another server than the one typed.
    public static func signInOrigin(_ hostInput: String, _ portInput: String, saved: String) -> String? {
        let shown = entryFields(saved)
        if parse(saved) != nil && shown.host == hostInput.trimmingCharacters(in: .whitespacesAndNewlines) && shown.port == portInput.trimmingCharacters(in: .whitespacesAndNewlines) { return saved }
        return fromHostAndPort(hostInput, portInput)?.origin
    }

    /// True when what was typed names a place outside the home network without asking for a secure connection: the app refuses to send the password that way.
    public static func needsSecureConnection(_ hostInput: String) -> Bool {
        let source = hostInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if source.isEmpty || source.lowercased().hasPrefix("https://") { return false }
        let host = hostOf(source)
        return !host.isEmpty && !isPrivateLanHost(host)
    }

    /// True when what was typed is a public IPv4 address (not a name, not an address of the house): it stops working the day the operator changes it.
    public static func usesPublicIpAddress(_ hostInput: String) -> Bool {
        let source = hostInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if source.isEmpty { return false }
        let host = hostOf(source)
        return octets(host) != nil && !isPrivateLanHost(host)
    }

    /// True when the address is plain HTTP: the password would cross the network in clear text, so the person is told and asked before it is sent.
    public static func isPlain(_ origin: String) -> Bool { origin.lowercased().hasPrefix("http://") }

    /// The four numbers of an IPv4 literal; nil for anything else and for a number with a leading zero (some resolvers read "010.0.0.1" as octal).
    static func octets(_ host: String) -> [Int]? {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy({ $0 >= "0" && $0 <= "9" }), part == "0" || !part.hasPrefix("0"), let n = Int(part), n <= 255 else { return nil }
            numbers.append(n)
        }
        return numbers
    }

    /// Plain HTTP is allowed only to a private-LAN or loopback IPv4 literal (or "localhost"): a name such as "10.attacker.example" merely starts like a private address.
    public static func isPrivateLanHost(_ host: String) -> Bool {
        if host == "localhost" { return true }
        guard let o = octets(host) else { return false }
        return o[0] == 127 || o[0] == 10 || (o[0] == 192 && o[1] == 168) || (o[0] == 172 && (16...31).contains(o[1]))
    }

    public static func parse(_ value: String) -> ServerEndpoint? {
        guard let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)), let scheme = url.scheme, let host = url.host, !host.isEmpty else { return nil }
        if let port = url.port, !(1...65535).contains(port) { return nil }
        let accepted = scheme == "https" || (scheme == "http" && isPrivateLanHost(host))
        if !accepted || url.user != nil || url.password != nil || url.query != nil || url.fragment != nil { return nil }
        if !(url.path.isEmpty || url.path == "/") { return nil }
        // an address of version 6 is written between brackets in an origin, as the Android app writes it
        let shown = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return ServerEndpoint(origin: "\(scheme)://\(shown)" + (url.port.map { ":\($0)" } ?? ""))
    }
}

/// Where the phone is, as far as the choice of address goes.
public enum NetworkPlace: String, Sendable { case home, away, unknown }

/// The two addresses of one installation: the private one used at home and the one used away (a name that follows the house, or the address of the VPN). Either may be empty.
public struct DualEndpoint: Equatable, Sendable {
    public var home: ServerEndpoint?
    public var away: ServerEndpoint?
    public init(home: ServerEndpoint?, away: ServerEndpoint?) { self.home = home; self.away = away }

    /// The address to use now: at home the private one, away the remote one; with only one address, that one; when the place is not known yet, the private one if there is one.
    public func chosen(for place: NetworkPlace) -> ServerEndpoint? {
        switch place {
        case .home: return home ?? away
        case .away: return away ?? home
        case .unknown: return home ?? away
        }
    }

    /// The other address, tried when the chosen one does not answer.
    public func alternative(to used: ServerEndpoint) -> ServerEndpoint? {
        if used == home, let away, away != used { return away }
        if used == away, let home, home != used { return home }
        return nil
    }
}
