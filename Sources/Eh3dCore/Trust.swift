// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Trust.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - trust in the certificate of the server: trust on first use of the public key of the installation's certificate authority (or of the server's own certificate), kept per server,
// or a pin that came in a QR code from Studio. The calculation of the hash of a key is done by the app (it needs the system's crypto); the decision is made here, where a test can reach it.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// A new key of `host` in a chain the system trusts, waiting for the person to accept it.
public struct RenewedCertificate: Equatable, Sendable {
    public let host: String
    public let pin: String
    public init(host: String, pin: String) { self.host = host; self.pin = pin }
}

public enum PinDecision: Equatable, Sendable {
    /// The chain holds a key already pinned for this server.
    case trusted
    /// Nothing is pinned yet and the system already trusts the chain: this pin is kept for next time.
    case firstUse(pin: String)
    /// The key changed, the server was already seen with a certificate the system trusts and the system trusts the new one: refused until the person accepts it, with no pairing again.
    case renewed(pin: String)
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
    private func publicKey(_ host: String) -> String { "pinpublic_" + host.lowercased() }

    /// Whether a kept key of `host` has been seen in a chain the system trusts: only then can a renewed certificate be accepted.
    public func isPublic(_ host: String) -> Bool { store.get(publicKey(host)) != nil }

    /// Records what `isPublic` answers.
    public func markPublic(_ host: String) { store.put(publicKey(host), "1") }

    /// The next certificate of `host` is judged by its kept keys only, until one is seen again in a chain the system trusts.
    public func unmarkPublic(_ host: String) { store.remove(publicKey(host)) }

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

    public func clear(for host: String) { store.remove(key(host)); unmarkPublic(host) }

    /// A SHA-256 in base64 is 44 characters with one "=" at the end.
    public static func isWellFormed(_ pin: String) -> Bool {
        pin.count == 44 && pin.hasSuffix("=") && pin.dropLast().allSatisfy { $0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" } && pin.allSatisfy(\.isASCII)
    }

    /// Decides about a chain: `chainPins` are the pins of every certificate of the chain, the leaf first; `systemTrusts` is the answer of the system's own evaluation.
    public func decide(host: String, chainPins: [String], systemTrusts: Bool, verifiedPins: [String]? = nil) -> PinDecision {
        let kept = pins(for: host)
        if PinStore.usable(chainPins, systemTrusts: systemTrusts, verified: verifiedPins).contains(where: { kept.contains($0) }) { return .trusted }
        guard let first = chainPins.first else { return .mismatch }
        // a chain the system does not trust (self-signed, private authority) never replaces a kept key, and neither does a public one for a server never seen with such a chain
        if !kept.isEmpty { return systemTrusts && isPublic(host) ? .renewed(pin: chainPins.count > 1 ? chainPins[1] : first) : .mismatch }
        // a public chain pins the issuer of the leaf (not the public root, which signs for everybody); a private one pins the installation's own authority, the top of the chain;
        // a server that stands alone pins its own key
        return systemTrusts ? .firstUse(pin: chainPins.count > 1 ? chainPins[1] : first) : .unknownAuthority(pin: chainPins[chainPins.count - 1])
    }

    /// Whether `decision` lets the connection go on, keeping what has to be kept. A renewed certificate does not: nothing of it is kept until a person accepts it (`accept`).
    public func take(_ decision: PinDecision, host: String, systemTrusts: Bool) -> Bool {
        switch decision {
        case .trusted: if systemTrusts { markPublic(host) }; return true
        case .firstUse(let pin): add(pin, for: host); markPublic(host); return true
        case .renewed, .mismatch, .unknownAuthority: return false
        }
    }

    /// The person accepted the new certificate that was shown: its key is kept too.
    public func accept(_ shown: RenewedCertificate) { add(shown.pin, for: shown.host) }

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
