// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/NodeUpdates.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the state of the update of the firmware of the drilling nodes, read only (`GET /api/v1/node-updates` and `.../{id}/info`, docs/NODE_UPDATE.md of EH3D-SERVER).
// The phone registers, sends and revokes nothing: there is no order for it here. The key of a node is in no answer the phone reads.
import Foundation

/// A node registered on the server for updates. `kind` is `bungard` or `aux`.
public struct UpdateNode: Equatable, Sendable {
    public let id: String
    public let name: String
    public let kind: String
    public let board: String
    public let machine: String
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
        return UpdateNode(id: id, name: text("name").isEmpty ? id : text("name"), kind: text("kind"), board: text("board"), machine: text("machine"))
    }
    return NodeUpdateList(enabled: enabled, nodes: nodes)
}

/// The answer of `GET /node-updates/{id}/info`, or nil when it has no version. A node that does not say it takes updates does not.
public func parseUpdateNodeInfo(_ body: String) -> UpdateNodeInfo? {
    guard let root = object(body), let version = root["version"] as? String, !version.isEmpty else { return nil }
    return UpdateNodeInfo(version: version, takesUpdates: flag(root["enabled"]) == true)
}
