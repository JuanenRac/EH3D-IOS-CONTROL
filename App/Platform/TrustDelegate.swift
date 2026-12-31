// =============================================================================
// EH3D-IOS-CONTROL - App/Platform/TrustDelegate.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the rules for the certificate of the server: the system's own checks, plus the pin of the installation's key kept the first time (or paired with a QR code of Studio).
// The decision is Eh3dCore's `PinStore.decide`; here are the parts that need the system: reading the keys of the chain and hashing them.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import CryptoKit
import Security
import Eh3dCore

final class TrustDelegate: NSObject, URLSessionDelegate {
    /// The key of the switch of the pinning in the preferences (on by default).
    static let pinSwitch = "pin_server_key"
    private let pins: PinStore
    /// Off: a secure connection is judged by the system's authorities alone and no key of a server is kept.
    var pinning = true
    private let lock = NSLock()
    private var mismatchHost: String?
    private var unpairedHost: String?
    private var renewed: RenewedCertificate?
    /// Told of a new certificate that waits for the person; called from the queue of the connection.
    var onRenewed: (@Sendable (RenewedCertificate) -> Void)?
    /// Set when a first-use pin is kept, so the screen can say "paired with this server".
    var onPinned: ((String, String) -> Void)?

    init(pins: PinStore) { self.pins = pins }

    /// True once if a server with an authority of its own was refused because this phone has not paired with it yet.
    func takeUnpaired() -> Bool { lock.lock(); defer { lock.unlock() }; let had = unpairedHost != nil; unpairedHost = nil; return had }

    /// True once if a certificate was refused because it did not match the pin.
    func takeMismatch() -> Bool { lock.lock(); defer { lock.unlock() }; let had = mismatchHost != nil; mismatchHost = nil; return had }

    /// The person accepted `shown`: true when it is still the certificate that waits, and its key is kept.
    func acceptRenewed(_ shown: RenewedCertificate) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard shown == renewed else { return false }
        pins.accept(shown)
        renewed = nil
        return true
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil); return
        }
        if !pinning { completionHandler(.performDefaultHandling, nil); return }
        let host = challenge.protectionSpace.host
        lock.lock(); mismatchHost = nil; unpairedHost = nil; lock.unlock()   // what was refused before says nothing about this connection
        // plain HTTP to the house never gets here; for https the system decides first
        var error: CFError?
        let systemTrusts = SecTrustEvaluateWithError(trust, &error)
        let chain = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
        let hashes = chain.compactMap(TrustDelegate.spkiPin)
        // when the system does not trust the chain, a pin only counts for a certificate that the chain really leads to (see `evaluates`)
        var verified: [String]?
        if !systemTrusts {
            verified = []
            let kept = pins.pins(for: host)
            for certificate in chain {
                guard let pin = TrustDelegate.spkiPin(certificate), kept.contains(pin) else { continue }
                if TrustDelegate.evaluates(trust, anchoredAt: certificate) { verified = [pin]; break }
            }
        }
        let decision = pins.decide(host: host, chainPins: hashes, systemTrusts: systemTrusts, verifiedPins: verified)
        if pins.take(decision, host: host, systemTrusts: systemTrusts) {
            if case .firstUse(let pin) = decision { onPinned?(host, pin) }
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        switch decision {
        case .unknownAuthority:
            // a private authority nobody paired with: refused; the person pairs from Settings (QR code of Studio) first
            lock.lock(); unpairedHost = host; lock.unlock()
        case .renewed(let pin):
            let shown = RenewedCertificate(host: host, pin: pin)
            lock.lock(); mismatchHost = host; renewed = shown; lock.unlock()
            onRenewed?(shown)
        default:
            lock.lock(); mismatchHost = host; lock.unlock()
        }
        completionHandler(.cancelAuthenticationChallenge, nil)
    }

    /// Evaluates the chain again with `anchor` as the only certificate it may end in: true when the leaf is signed through the chain up to it, in date, and made for the host. A certificate that is merely
    /// present in the chain, behind a leaf that the anchor never signed, fails here.
    static func evaluates(_ trust: SecTrust, anchoredAt anchor: SecCertificate) -> Bool {
        SecTrustSetAnchorCertificates(trust, [anchor] as CFArray)
        SecTrustSetAnchorCertificatesOnly(trust, true)
        return SecTrustEvaluateWithError(trust, nil)
    }

    /// The base64 SHA-256 of the SubjectPublicKeyInfo of a certificate: the usual pin. The system gives the bare key, so the header of its algorithm is put in front.
    static func spkiPin(_ certificate: SecCertificate) -> String? {
        guard let key = SecCertificateCopyKey(certificate), let attributes = SecKeyCopyAttributes(key) as? [String: Any],
              let type = attributes[kSecAttrKeyType as String] as? String, let bits = attributes[kSecAttrKeySizeInBits as String] as? Int,
              let raw = SecKeyCopyExternalRepresentation(key, nil) as Data? else { return nil }
        let rsa = kSecAttrKeyTypeRSA as String, ec = kSecAttrKeyTypeECSECPrimeRandom as String  // named first: a cast cannot stand in a pattern
        let header: [UInt8]
        switch (type, bits) {
        case (rsa, 2048): header = [0x30, 0x82, 0x01, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0f, 0x00]
        case (rsa, 3072): header = [0x30, 0x82, 0x01, 0xa2, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x8f, 0x00]
        case (rsa, 4096): header = [0x30, 0x82, 0x02, 0x22, 0x30, 0x0d, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0f, 0x00]
        case (ec, 521): header = [0x30, 0x81, 0x9b, 0x30, 0x10, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x05, 0x2b, 0x81, 0x04, 0x00, 0x23, 0x03, 0x81, 0x86, 0x00]
        case (ec, 256): header = [0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00]
        case (ec, 384): header = [0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x05, 0x2b, 0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00]
        default: return nil
        }
        return Data(SHA256.hash(data: Data(header) + raw)).base64EncodedString()
    }
}
