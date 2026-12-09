// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Trust.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - trust in the certificate of the server: trust on first use of the public key of the installation's certificate authority (or of the server's own certificate), kept per server,
// or a pin that came in a QR code from Studio. The calculation of the hash of a key is done by the app (it needs the system's crypto); the decision is made here, where a test can reach it.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public enum PinDecision: Equatable, Sendable {
    /// The chain holds a key already pinned for this server.
    case trusted
    /// Nothing is pinned yet and the system already trusts the chain: this pin is kept for next time.
    case firstUse(pin: String)
    /// A pin exists and nothing in the chain matches it: the connection is refused and the person told.
    case mismatch
    /// Nothing is pinned and the system does not trust the chain either (a private certificate authority): the person must pair first (QR or confirming the fingerprint).
    case unknownAuthority(pin: String)
}

/// The pins kept for each server, as the base64 SHA-256 of the public key (SPKI) of a certificate. More than one pin may be kept (a renewed certificate, a backup key).
public final class PinStore {
    private let store: KeyValueStore
    public init(_ store: KeyValueStore) { self.store = store }

    private func key(_ host: String) -> String { "pin_" + host.lowercased() }

    public func pins(for host: String) -> [String] {
        (store.get(key(host)) ?? "").split(separator: ",").map(String.init).filter { !$0.isEmpty }
    }

    /// Adds a pin; a host keeps at most four, the newest last.
    public func add(_ pin: String, for host: String) {
        let clean = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard PinStore.isWellFormed(clean) else { return }
        var list = pins(for: host).filter { $0 != clean }
        list.append(clean)
        store.put(key(host), list.suffix(4).joined(separator: ","))
    }

    public func clear(for host: String) { store.remove(key(host)) }

    /// A SHA-256 in base64 is 44 characters with one "=" at the end.
    public static func isWellFormed(_ pin: String) -> Bool {
        pin.count == 44 && pin.hasSuffix("=") && pin.dropLast().allSatisfy { $0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" } && pin.allSatisfy(\.isASCII)
    }

    /// Decides about a chain: `chainPins` are the pins of every certificate of the chain, the leaf first; `systemTrusts` is the answer of the system's own evaluation.
    public func decide(host: String, chainPins: [String], systemTrusts: Bool, verifiedPins: [String]? = nil) -> PinDecision {
        let kept = pins(for: host)
        if !kept.isEmpty { return PinStore.usable(chainPins, systemTrusts: systemTrusts, verified: verifiedPins).contains { kept.contains($0) } ? .trusted : .mismatch }
        guard let first = chainPins.first else { return .mismatch }
        // a public chain pins the issuer of the leaf (not the public root, which signs for everybody); a private one pins the installation's own authority, the top of the chain;
        // a server that stands alone pins its own key
        return systemTrusts ? .firstUse(pin: chainPins.count > 1 ? chainPins[1] : first) : .unknownAuthority(pin: chainPins[chainPins.count - 1])
    }

    /// The pins of a chain that may count: all of them when the system trusts the chain; otherwise only those the app proved by evaluating the chain with that certificate as the only anchor (a signed
    /// path from the leaf to it, in date, for the host). `verified` nil means the caller did not check (tests).
    static func usable(_ chainPins: [String], systemTrusts: Bool, verified: [String]?) -> [String] {
        if systemTrusts { return chainPins }
        guard let verified else { return chainPins }
        return chainPins.filter { verified.contains($0) }
    }

    /// The pin that a QR code of EH3D-STUDIO carries: `eh3d-pin:<base64>` (optionally `eh3d-pin:<host>:<base64>`); nil for anything else.
    public static func parseQr(_ text: String) -> (host: String?, pin: String)? {
        let prefix = "eh3d-pin:"
        let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard source.hasPrefix(prefix) else { return nil }
        let rest = String(source.dropFirst(prefix.count))
        if isWellFormed(rest) { return (nil, rest) }
        guard let split = rest.lastIndex(of: ":") else { return nil }
        let host = String(rest[rest.startIndex..<split]), pin = String(rest[rest.index(after: split)...])
        return (!host.isEmpty && isWellFormed(pin)) ? (host, pin) : nil
    }
}
