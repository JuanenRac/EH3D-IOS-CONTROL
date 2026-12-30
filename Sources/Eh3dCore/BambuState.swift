// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/BambuState.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the state of a machine of the plugin `bambu` (`GET /work/machines/{id}/state`, document `eh3d.bambu.state/1`), read only. What the printer did not say stays nil, never zero;
// a field of the wrong kind is dropped and a list is cut. The same rules as the Android app (model/BambuState.kt); both walk `bambu_state_cases.json`.
import Foundation

public let bambuStateSchema = "eh3d.bambu.state/1"
/// The phone never asks again sooner than this, whatever the server says (the least interval of the server).
public let bambuMinWaitS = 5
private let maxBambuRows = 32

public struct BambuTray: Equatable, Sendable {
    public let unit: Int
    public let slot: Int
    public let material: String
    public let remainPct: Double?
    public let active: Bool
}

/// `evidence` is `simulator`, `capture` or `network`; `linkError` is empty, `lost`, `untrusted`, `refused`, `certificate_changed` or `other`; `fresh` false: the server answered what it already had.
public struct BambuReading: Equatable, Sendable {
    public let state: String
    public let health: String
    public let evidence: String
    public let fresh: Bool
    public let ageS: Int?
    public let waitS: Int
    public let linkError: String
    public let temperatures: [PrinterTemperature]
    public let jobName: String
    public let progressPct: Double?
    public let remainingS: Int?
    public let layer: Int?
    public let layers: Int?
    public let fanPartPct: Double?
    public let fanAuxPct: Double?
    public let fanChamberPct: Double?
    public let nozzleMm: Double?
    public let wifiDbm: Double?
    public let trays: [BambuTray]
    public let alerts: [PrinterAlert]
}

private typealias BambuJson = [String: Any]

private func text(_ json: BambuJson?, _ key: String) -> String { cleanPrinterText(json?[key] as? String ?? "") }
private func isFlag(_ number: NSNumber) -> Bool { String(cString: number.objCType) == "c" }
private func real(_ json: BambuJson?, _ key: String) -> Double? {
    guard let number = json?[key] as? NSNumber, !isFlag(number), number.doubleValue.isFinite else { return nil }
    return number.doubleValue
}
private func whole(_ json: BambuJson?, _ key: String) -> Int? {
    guard let value = real(json, key), value >= 0, value <= 1e12, value == value.rounded(.down) else { return nil }
    return Int(value)
}
private func rows(_ value: Any?) -> [BambuJson] { ((value as? [Any]) ?? []).prefix(maxBambuRows).compactMap { $0 as? BambuJson } }

/// The answer of the state route, or nil when it is not one the app understands.
public func parseBambuReading(_ body: String) -> BambuReading? {
    guard let answer = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? BambuJson, let state = answer["state"] as? BambuJson,
          state["schema"] as? String == bambuStateSchema else { return nil }
    let said = text(answer, "health")
    let health = ["ok", "ended", "no_report", "source_error"].contains(said) ? said : "source_error"
    let linkError: String
    switch text(answer["read"] as? BambuJson, "source_error") {
    case "": linkError = ""
    case "bambu-link-lost": linkError = "lost"
    case "bambu-link-untrusted": linkError = "untrusted"
    case "bambu-link-refused": linkError = "refused"
    case "bambu-certificate-changed": linkError = "certificate_changed"
    default: linkError = "other"
    }
    let job = state["job"] as? BambuJson
    let fans = state["fans"] as? BambuJson
    let ams = state["ams"] as? BambuJson
    let inUse = ams?["active_tray"] as? BambuJson
    var trays: [BambuTray] = []
    for unit in rows(ams?["units"]) {
        for tray in rows(unit["trays"]) {
            guard let u = whole(unit, "id"), let s = whole(tray, "id"), trays.count < maxBambuRows else { continue }
            let active = inUse?["kind"] as? String == "slot" && whole(inUse, "unit") == u && whole(inUse, "slot") == s
            trays.append(BambuTray(unit: u, slot: s, material: text(tray, "material"), remainPct: real(tray, "remain_pct"), active: active))
        }
    }
    let temperatures = rows(state["temperatures"])
        .filter { ["nozzle", "bed", "chamber"].contains(text($0, "name")) }
        .map { PrinterTemperature(name: text($0, "name"), currentC: real($0, "current_c"), targetC: real($0, "target_c")) }
    let alerts = rows(state["alerts"]).filter { !text($0, "code").isEmpty }.map { a -> PrinterAlert in
        let severity = text(a, "severity")
        return PrinterAlert(severity: ["error", "warning", "info"].contains(severity) ? severity : "warning", code: text(a, "code"), message: "")
    }
    let word = text(state, "state")
    let evidence = text(answer, "evidence")
    return BambuReading(
        state: printerStates.contains(word) ? word : "unknown", health: health, evidence: evidence.isEmpty ? "unvalidated" : evidence, fresh: (answer["fresh"] as? Bool) ?? false,
        ageS: whole(answer, "age_s"), waitS: max(bambuMinWaitS, whole(answer, "next_read_in_s") ?? 0), linkError: linkError, temperatures: temperatures,
        jobName: text(job, "name"), progressPct: real(job, "progress_pct"), remainingS: whole(job, "remaining_s"), layer: whole(job, "layer"), layers: whole(job, "layers"),
        fanPartPct: real(fans, "part_pct"), fanAuxPct: real(fans, "aux_pct"), fanChamberPct: real(fans, "chamber_pct"),
        nozzleMm: real(state, "nozzle_diameter_mm"), wifiDbm: real(state, "wifi_dbm"), trays: trays, alerts: alerts)
}

/// What is wrong with the reading, as the key of the tables of languages; nil while the server says it is all right.
public func bambuHealthSentence(_ health: String, _ linkError: String) -> String? {
    if linkError == "lost" { return "Se perdió la conexión del servidor con la impresora." }
    if linkError == "untrusted" { return "El servidor no se fía del certificado de la impresora." }
    if linkError == "refused" { return "La impresora rechazó la conexión del servidor." }
    if linkError == "certificate_changed" { return "La impresora muestra otro certificado que el recordado." }
    if linkError == "other" || health == "source_error" { return "El servidor no puede leer la impresora." }
    if health == "no_report" { return "La impresora todavía no ha dicho nada." }
    if health == "ended" { return "La grabación ha terminado." }
    return nil
}
