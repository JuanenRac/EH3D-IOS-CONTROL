// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/NodeUpdates.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the update of the firmware of the drilling nodes (`/api/v1/node-updates`, docs/NODE_UPDATE.md of EH3D-SERVER): an administrator reads the nodes,
// has an image checked and confirms it with the password (and the code) typed again. The phone registers and revokes no node. The key of a node is in no answer the phone reads.
import Foundation

/// A node registered on the server for updates. `kind` is `bungard` or `aux`.
public struct UpdateNode: Equatable, Sendable {
    public let id: String
    public let name: String
    public let kind: String
    public let board: String
    public let machine: String
    /// `https` when the server reaches the node over HTTPS: then its certificate has to be confirmed before anything is asked of it. A server without HTTPS says neither.
    public var https = false
    public var confirmed = ""
    public var changed = ""
    public var needsCertificate: Bool { https && confirmed.isEmpty }
}

/// The list of the server. The page shows it only while `enabled` is true (the switch `node_update_enabled`, off by default).
public struct NodeUpdateList: Equatable, Sendable {
    public let enabled: Bool
    public let nodes: [UpdateNode]
}

/// What the node itself says when the server asks it: the version it runs, and whether it takes updates from the server.
public struct UpdateNodeInfo: Equatable, Sendable {
    public let version: String
    public let takesUpdates: Bool
}

private func object(_ body: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any] }

/// A JSON true or false, never a number that looks like one.
private func flag(_ value: Any?) -> Bool? {
    guard let number = value as? NSNumber, String(cString: number.objCType) == "c" else { return nil }
    return number.boolValue
}

/// The answer of `GET /node-updates`, or nil when it is not that answer. A node without an id is left out.
public func parseNodeUpdates(_ body: String) -> NodeUpdateList? {
    guard let root = object(body), let enabled = flag(root["enabled"]), let list = root["nodes"] as? [Any] else { return nil }
    let nodes = list.compactMap { item -> UpdateNode? in
        guard let n = item as? [String: Any], let id = n["id"] as? String, !id.isEmpty else { return nil }
        let text = { (key: String) -> String in n[key] as? String ?? "" }
        return UpdateNode(id: id, name: text("name").isEmpty ? id : text("name"), kind: text("kind"), board: text("board"), machine: text("machine"), https: text("scheme") == "https", confirmed: text("certificate_sha256"), changed: text("certificate_changed"))
    }
    return NodeUpdateList(enabled: enabled, nodes: nodes)
}

/// The answer of `GET /node-updates/{id}/info`, or nil when it has no version. A node that does not say it takes updates does not.
public func parseUpdateNodeInfo(_ body: String) -> UpdateNodeInfo? {
    guard let root = object(body), let version = root["version"] as? String, !version.isEmpty else { return nil }
    return UpdateNodeInfo(version: version, takesUpdates: flag(root["enabled"]) == true)
}

/// The largest image the server takes, and the largest `.sig` file (docs/NODE_UPDATE.md).
public let maxFirmwareBytes = 8 * 1024 * 1024
public let maxSignatureBytes = 2048

/// The image the server checked for one node and keeps for ten minutes; nothing is written on the node yet.
public struct CheckedImage: Equatable, Sendable {
    public let node: String
    public let sha256: String
    public let version: String
    public let fromVersion: String
    public let board: String
    public let bytes: Int
}

/// The answer of `POST /node-updates/{id}/image`, or nil when it is not that answer: without the hash and both versions there is nothing to confirm.
public func parseCheckedImage(_ body: String) -> CheckedImage? {
    guard let root = object(body) else { return nil }
    let word = { (key: String) -> String in root[key] as? String ?? "" }
    let checked = CheckedImage(node: word("node"), sha256: word("sha256"), version: word("version"), fromVersion: word("from_version"), board: word("board"), bytes: (root["bytes"] as? NSNumber)?.intValue ?? 0)
    let hash = checked.sha256.count == 64 && checked.sha256.allSatisfy { "0123456789abcdef".contains($0) }
    return !checked.node.isEmpty && hash && !checked.version.isEmpty && !checked.fromVersion.isEmpty ? checked : nil
}

/// Whether the answer of `POST /node-updates/{id}/send` says the node took the image and is restarting.
public func parseRestarting(_ body: String) -> Bool {
    guard let root = object(body) else { return false }
    return flag(root["ok"]) == true && root["state"] as? String == "restarting"
}

private func written(_ body: [String: Any]) -> String {
    let data = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data("{}".utf8)
    return String(decoding: data, as: UTF8.self)
}

private func wholeHash(_ text: String) -> Bool { text.count == 64 && text.allSatisfy { "0123456789abcdef".contains($0) } }

/// The fingerprint a node shows now (`GET /node-updates/{id}/certificate`), or nil when the answer has no whole SHA-256.
public func parseShownCertificate(_ body: String) -> String? {
    guard let shown = object(body)?["shown_sha256"] as? String, wholeHash(shown) else { return nil }
    return shown
}

/// The body of the check of an image.
public func imageBody(_ image: Data, signature: String) -> String { written(["image": image.base64EncodedString(), "signature": signature]) }

/// The body of the confirmation of that very image, with the password of the login typed again and the code of the second step when there is one.
public func sendBody(_ sha256: String, identity: Identity) -> String {
    var body: [String: Any] = ["sha256": sha256, "confirm": true, "account_password": identity.password]
    let code = TwoStep.clean(identity.code)
    if !code.isEmpty { body["code"] = code }
    return written(body)
}

/// The body that trusts the certificate the person compared, with the password (and the code) typed again.
public func certificateBody(_ sha256: String, identity: Identity) -> String { sendBody(sha256, identity: identity) }

/// The refusals about who asks: the image stays checked on the server, so the person can type again.
public func keepsCheckedImage(_ code: String) -> Bool {
    ["account_password_required", "account_code_required", "wrong_password", "totp_invalid", "totp_used", "throttled"].contains(code)
}

/// Whether nothing is known of what became of a confirmation: it went out and no clear answer came back, so the node may be updating.
public func updateMayBeRunning(status: Int, neverSent: Bool) -> Bool { !neverSent && (status == 0 || (200...299).contains(status)) }
