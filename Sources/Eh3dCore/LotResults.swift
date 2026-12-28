// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/LotResults.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the results of the production lots of an `.eh3d` file of the project store of the server, read only (the branch `production`,
// `GET /api/v1/apps/{app}/projects/{id}/fabrication/branches/production?file=`, docs/FABRICATION.md of EH3D-SERVER). The phone imports, signs and writes nothing. The codes of the operators and stations are not read.
import Foundation

/// The applications of the store whose projects the page lists.
public let lotApps = ["studio", "pcb", "cad"]

/// The most failed serials and issues the page lists of one lot; the counts are always of all of them.
public let lotListMax = 50

public struct StoreProject: Equatable, Sendable {
    public let id: String
    public let name: String
}

public struct LotIssue: Equatable, Sendable {
    public let code: String
    public let serial: String
    public let step: String
    public let action: String
    public let note: String
}

/// One lot. `failed` counts the units whose result is not `pass`, as the server counts them.
public struct LotResult: Equatable, Sendable {
    public let lot: String
    public let quantity: Int
    public let units: Int
    public let failed: Int
    public let failedSerials: [String]
    public let release: String
    public let prototype: Bool
    public let issueCount: Int
    public let issues: [LotIssue]
}

public struct LotResults: Equatable, Sendable {
    public let encrypted: Bool
    public let lots: [LotResult]
}

private func object(_ body: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any] }

private func text(_ json: [String: Any], _ key: String) -> String { json[key] as? String ?? "" }

private func objects(_ json: [String: Any], _ key: String) -> [[String: Any]]? { (json[key] as? [Any]).map { $0.compactMap { $0 as? [String: Any] } } }

/// A JSON true or false, never a number that looks like one.
private func flag(_ value: Any?) -> Bool? {
    guard let number = value as? NSNumber, String(cString: number.objCType) == "c" else { return nil }
    return number.boolValue
}

/// The answer of `GET /apps/{app}/projects`, or nil when it is not that answer.
public func parseStoreProjects(_ body: String) -> [StoreProject]? {
    guard let root = object(body), let items = objects(root, "items") else { return nil }
    return items.filter { !text($0, "id").isEmpty }.map { StoreProject(id: text($0, "id"), name: text($0, "name").isEmpty ? text($0, "id") : text($0, "name")) }
}

/// The names of the `.eh3d` files of the answer of `GET /apps/{app}/projects/{id}/files`, or nil when it is not that answer.
public func parseStoreEh3dFiles(_ body: String) -> [String]? {
    guard let root = object(body), let files = objects(root, "files") else { return nil }
    return files.map { text($0, "name") }.filter { $0.lowercased().hasSuffix(".eh3d") }
}

/// The answer of the branch `production`, or nil when it is not that answer. A file without the branch has no lots.
public func parseLotResults(_ body: String) -> LotResults? {
    guard let root = object(body), root["branch"] as? String == "production", let encrypted = flag(root["encrypted"]) else { return nil }
    let lots = root["lots"] as? [String: Any] ?? [:]
    return LotResults(encrypted: encrypted, lots: lots.keys.sorted().compactMap { name -> LotResult? in
        guard let view = lots[name] as? [String: Any] else { return nil }
        let record = view["record"] as? [String: Any] ?? [:]
        let units = objects(view, "units") ?? []
        let failed = units.filter { text($0, "result") != "pass" }
        let issues = objects(view, "issues") ?? []
        return LotResult(
            lot: name, quantity: (record["quantity"] as? NSNumber)?.intValue ?? 0, units: units.count, failed: failed.count, failedSerials: failed.prefix(lotListMax).map { text($0, "serial") },
            release: text(record, "release"), prototype: flag(record["prototype"]) == true, issueCount: issues.count,
            issues: issues.prefix(lotListMax).map { LotIssue(code: text($0, "code"), serial: text($0, "serial"), step: text($0, "step"), action: text($0, "action"), note: text($0, "note")) })
    })
}
