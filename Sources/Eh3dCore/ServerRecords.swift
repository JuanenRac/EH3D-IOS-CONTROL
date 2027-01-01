// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/ServerRecords.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what the server keeps and the phone shows: the revisions of the projects (withdraw and restore), the processes of the pick-and-place boards and the results of the laser
// material tests (read only), the outputs of a head node (the phone only switches them off) and the files of a Bambu Lab printer (list and download). The same rules as the Android app.
import Foundation

private func object(_ body: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any] }
private func words(_ json: [String: Any], _ key: String) -> String { json[key] as? String ?? "" }
private func number(_ json: [String: Any], _ key: String) -> Double? { (json[key] as? NSNumber)?.doubleValue }
private func objects(_ value: Any?) -> [[String: Any]] { (value as? [Any])?.compactMap { $0 as? [String: Any] } ?? [] }

/// One revision of a project. `withdrawnBy` is nil while it is in force.
public struct Revision: Equatable, Sendable {
    public let number: Int
    public let by: String
    public let at: Int
    public let withdrawnBy: String?
}

public struct SharedProject: Equatable, Sendable {
    public let id: String
    public let name: String
    public let owner: String
    public let head: Int
    public let withdrawnCount: Int
    public let revisions: [Revision]
}

private func sharedProject(_ p: [String: Any]) -> SharedProject? {
    let id = words(p, "id")
    if id.isEmpty { return nil }
    let revisions = objects(p["revisions"]).compactMap { r -> Revision? in
        guard let n = number(r, "number") else { return nil }
        return Revision(number: Int(n), by: words(r, "by"), at: Int(number(r, "at") ?? 0), withdrawnBy: (r["withdrawn"] as? [String: Any]).map { words($0, "by") })
    }.sorted { $0.number > $1.number }
    let name = words(p, "name")
    return SharedProject(id: id, name: name.isEmpty ? id : name, owner: words(p, "owner"), head: Int(number(p, "head") ?? 0), withdrawnCount: Int(number(p, "withdrawn_count") ?? 0), revisions: revisions)
}

/// The answer of `GET /projects` (a list), or nil when it is not that answer.
public func parseSharedProjects(_ body: String) -> [SharedProject]? {
    guard let list = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [Any] else { return nil }
    return list.compactMap { $0 as? [String: Any] }.compactMap(sharedProject)
}

/// The answer of `GET /projects/{id}`, or nil when it is not that answer.
public func parseSharedProject(_ body: String) -> SharedProject? {
    guard let root = object(body), root["revisions"] is [Any] else { return nil }
    return sharedProject(root)
}

/// Withdraw and restore are offered to the owner of the project and to an administrator, never to a login that only looks; the server decides again.
public func mayWithdraw(_ project: SharedProject, user: String, operator canOperate: Bool, admin: Bool) -> Bool {
    canOperate && (admin || (!user.isEmpty && user == project.owner))
}

/// A phase of a process: `state` is `pending`, `going` or `done`, and anything else is kept as the server said it.
public struct ProcessPhase: Equatable, Sendable {
    public let name: String
    public let state: String
    public let tasks: [String]
}

public struct BoardProcess: Equatable, Sendable {
    public let id: String
    public let name: String
    public let job: String
    public let by: String
    public let phases: [ProcessPhase]
}

public func parseProcesses(_ body: String) -> [BoardProcess]? {
    guard let list = object(body)?["processes"] as? [Any] else { return nil }
    return objects(list).filter { !words($0, "id").isEmpty }.map { p in
        let phases = objects(p["phases"]).map { ProcessPhase(name: words($0, "name"), state: words($0, "state"), tasks: ($0["tasks"] as? [Any])?.compactMap { $0 as? String } ?? []) }
        let name = words(p, "name")
        return BoardProcess(id: words(p, "id"), name: name.isEmpty ? words(p, "id") : name, job: words(p, "job"), by: words(p, "by"), phases: phases)
    }
}

/// One result of a material test. A number the server did not give stays nil.
public struct MaterialTest: Equatable, Sendable {
    public let id: String
    public let material: String
    public let kind: String
    public let thicknessMm: Double?
    public let powerPct: Double?
    public let speedMmMin: Double?
    public let passes: Int?
    public let intervalMm: Double?
    public let kerfMm: Double?
    public let machine: String
    public let note: String
}

public func parseMaterialTests(_ body: String) -> [MaterialTest]? {
    guard let list = object(body)?["tests"] as? [Any] else { return nil }
    return objects(list).filter { !words($0, "id").isEmpty }.map { t in
        MaterialTest(
            id: words(t, "id"), material: words(t, "material"), kind: words(t, "kind"), thicknessMm: number(t, "thickness_mm"), powerPct: number(t, "power_pct"), speedMmMin: number(t, "speed_mm_min"),
            passes: number(t, "passes").map { Int($0) }, intervalMm: number(t, "interval_mm"), kerfMm: number(t, "kerf_mm"), machine: words(t, "machine"), note: words(t, "note"))
    }
}

/// The actuators a head node can have (`/pnp/nodes/{id}/actuator`, 1 to 4).
public let headActuators = 4

public struct HeadActuator: Equatable, Sendable {
    public let id: Int
    public let configured: Bool
    public let percent: Int
    public let timedOut: Bool
}

/// What a head node says of its outputs; `dispenserPhase` is `idle`, `pulsing`, `retracting` or `priming`.
public struct HeadOutputs: Equatable, Sendable {
    public let actuators: [HeadActuator]
    public let dispenserConfigured: Bool
    public let dispenserPhase: String
}

public func parseHeadOutputs(_ body: String) -> HeadOutputs? {
    guard let root = object(body), let list = root["actuators"] as? [Any], let dispenser = root["dispenser"] as? [String: Any] else { return nil }
    let actuators = objects(list).compactMap { a -> HeadActuator? in
        guard let id = number(a, "id"), let percent = number(a, "percent") else { return nil }
        return HeadActuator(id: Int(id), configured: a["configured"] as? Bool == true, percent: Int(percent), timedOut: a["timed_out"] as? Bool == true)
    }
    return HeadOutputs(actuators: actuators, dispenserConfigured: dispenser["configured"] as? Bool == true, dispenserPhase: words(dispenser, "phase"))
}

/// The phase of the dispenser of a head in words; a word that is not of the contract is shown as the head said it.
public func dispenserPhaseText(_ phase: String, _ tr: (String) -> String) -> String {
    switch phase {
    case "idle": return tr("en reposo")
    case "pulsing": return tr("dosificando")
    case "retracting": return tr("retrayendo")
    case "priming": return tr("cebando")
    default: return phase
    }
}

/// What did not pass in the check of a head, or why it did not run, in words with the code of the node after them; what is not of the contract is shown as the head said it.
public func headFailureText(_ code: String, _ tr: (String) -> String) -> String {
    let words: String
    switch code {
    case "HEAD-T01": words = tr("el sensor en reposo lee un valor erróneo")
    case "HEAD-T02": words = tr("la válvula no hace suficiente vacío")
    case "HEAD-T03": words = tr("el vacío no cae al cerrar la válvula")
    case "HEAD-T04": words = tr("hay una pieza bajo la boquilla")
    case "HEAD-T05": words = tr("las luces no obedecen")
    case "safe_state": return tr("el cabezal está en estado seguro")
    case "busy": return tr("una boquilla está ocupada")
    case "fault": return tr("una boquilla está en fallo")
    case "stopped": return tr("una parada la cortó a medias")
    default: return code
    }
    return "\(words) (\(code))"
}

/// Whether the power typed for an actuator of a head can be sent: a whole number from 1 to 100.
public func headPowerValid(_ text: String) -> Bool { (1...100).contains(Int(text.trimmingCharacters(in: .whitespaces)) ?? 0) }

/// What follows an actuator that the head switched off by itself because its time ran out.
public func timedOutMark(_ timedOut: Bool) -> String { timedOut ? " ⏱" : "" }

/// How many files of a printer the list does not show.
public func skippedMark(_ skipped: Int) -> String { "⚠ +\(skipped)" }

/// The only orders a phone sends to the outputs of a head: they switch off. There is no body here that switches anything on.
public enum HeadOff {
    public static func actuator(_ id: Int) -> String { "{\"actuator\":\(id),\"percent\":0}" }
    public static func dispenser() -> String { "{\"action\":\"stop\"}" }
}

/// What a person may switch on at a head from the phone. The server takes it only while its switch `pnp_head_phone_outputs` is on (off by default) and after the password of
/// the login has been typed again; see `Eh3dApi.headSwitchOn`. The check of the head opens its valves, so it counts as switching on.
public enum HeadOn: Equatable, Sendable {
    case actuator(id: Int, percent: Int)
    case pulse
    case prime
    case check

    public var route: String {
        switch self {
        case .actuator: return "actuator"
        case .pulse, .prime: return "dispenser"
        case .check: return "selftest"
        }
    }

    public var body: String? {
        switch self {
        case let .actuator(id, percent): return "{\"actuator\":\(id),\"percent\":\(percent)}"
        case .pulse: return "{\"action\":\"pulse\"}"
        case .prime: return "{\"action\":\"prime\"}"
        case .check: return nil
        }
    }
}

/// The answer of the check of a head: passed only when the node says so; `failed` holds the codes of what did not pass, or why it did not run.
public struct HeadCheck: Equatable, Sendable {
    public let passed: Bool
    public let failed: [String]
}

public func parseHeadCheck(_ body: String) -> HeadCheck? {
    guard let root = object(body), let check = root["selftest"] as? [String: Any], let ok = check["ok"] as? Bool else { return nil }
    let ran = check["ran"] as? Bool == true
    let nozzles = objects(check["checks"] as? [Any] ?? []).filter { $0["ok"] as? Bool != true }.compactMap { $0["code"] as? String }.filter { !$0.isEmpty }
    // the lights are not one of the nozzles: their code comes apart
    let lights = check["lights_code"] as? String ?? ""
    let failed = nozzles + (check["lights_ok"] as? Bool == false && !lights.isEmpty && lights != "none" ? [lights] : [])
    let passed = ok && ran && failed.isEmpty
    let why = check["why"] as? String ?? ""
    return HeadCheck(passed: passed, failed: passed || !failed.isEmpty ? failed : [why].filter { !$0.isEmpty })
}

public struct PrinterFile: Equatable, Sendable {
    public let name: String
    public let bytes: Int
}

public struct PrinterFiles: Equatable, Sendable {
    public let files: [PrinterFile]
    public let skipped: Int
    public let maxBytes: Int
}

public func parsePrinterFiles(_ body: String) -> PrinterFiles? {
    guard let root = object(body), let list = root["files"] as? [Any] else { return nil }
    let files = objects(list).filter { !words($0, "name").isEmpty }.map { PrinterFile(name: words($0, "name"), bytes: Int(number($0, "bytes") ?? 0)) }
    return PrinterFiles(files: files, skipped: Int(number(root, "skipped") ?? 0), maxBytes: Int(number(root, "max_bytes") ?? 0))
}

/// The largest file that is kept when the server did not say its own limit.
public let printerFileFallbackMax = 1024 * 1024 * 1024

private let nameMax = 100

/// A name from the printer is text of an unknown origin: only its last part is offered, without the characters a file system refuses, never empty and never a path.
public func safeFileName(_ name: String) -> String {
    let last = name.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
    let refused = CharacterSet(charactersIn: ":*?\"<>|").union(.controlCharacters)
    var clean = String(String.UnicodeScalarView(last.unicodeScalars.filter { !refused.contains($0) }))
    clean = clean.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: ".")).trimmingCharacters(in: .whitespaces)
    if clean.isEmpty { return "printer.3mf" }
    if clean.count <= nameMax { return clean }
    var end = ""
    if let dot = clean.lastIndex(of: "."), clean.distance(from: dot, to: clean.endIndex) <= 10 { end = String(clean[dot...]) }
    return String(clean.prefix(nameMax - end.count)) + end
}
