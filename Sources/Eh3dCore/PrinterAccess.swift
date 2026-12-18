// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/PrinterAccess.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what a printer says in plain words (GET /printers/{id}/access?lang=, contract `eh3d.printers.access/1`) and how its last prints went (GET /printers/{id}/history?limit=, contract
// `eh3d.printers.history/1`) of EH3D-SERVER. Both are read only: the server only turns what the printers already said into words and keeps a bounded list of how the prints ended; nothing is asked of a
// printer. The words come from the server in the language asked for, so the phone does not rewrite them: it reads them field by field, cuts what is long and drops what is of another kind. The server says
// what is worth a sound or a voice (`sound`, `speak`, `large_text`) and the phone decides what to do with it. The Android app has the same rules (model/PrinterAccess.kt) and both walk the same file of cases
// (Cases/printer_access_cases.json). Simulator only: nothing here has talked to a real printer.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public let printerAccessSchema = "eh3d.printers.access/1"
public let printerHistorySchema = "eh3d.printers.history/1"

public let accessUrgencies = ["none", "info", "attention", "urgent"]
public let accessSounds = ["none", "soft", "alarm"]
public let historyKinds = ["started", "paused", "resumed", "finished", "failed", "cancelled", "error", "emergency"]

/// How many events the phone asks for (the server keeps 200 and cuts what is asked above that).
public let historyAsk = 50
public let historyKeptMax = 200
public let accessMaxAlerts = 32
private let maxSentence = 400
private let maxSpeak = 1000
private let maxAccessName = 128
private let maxAccessCode = 64

public struct AccessAlert: Equatable, Sendable {
    public let code: String
    public let urgency: String
    public let sound: String
    public let plain: String
    public let detail: String
}

/// The plain words of one printer. `speak` is empty when nothing is worth a voice; `reviewed` is false while no native speaker has reviewed the words of the server.
public struct PrinterAccess: Equatable, Sendable {
    public let printer: String
    public let name: String
    public let lang: String
    public let state: String
    public let summary: String
    public let urgency: String
    public let sound: String
    public let speak: String
    public let largeText: Bool
    public let reviewed: Bool
    public let alerts: [AccessAlert]
}

public struct HistoryEvent: Equatable, Sendable {
    public let atUnix: Int
    public let kind: String
    public let job: String
    public let alerts: [String]
    public init(atUnix: Int, kind: String, job: String, alerts: [String]) { self.atUnix = atUnix; self.kind = kind; self.job = job; self.alerts = alerts }
}

public struct PrinterHistory: Equatable, Sendable {
    public let printer: String
    public let kept: Int
    public let events: [HistoryEvent]
}

/// What the phone has for a printer: the words and the history, each nil when the server did not give it (an older server has neither route).
public struct PrinterWords: Equatable, Sendable {
    public let access: PrinterAccess?
    public let history: PrinterHistory?
    public init(access: PrinterAccess?, history: PrinterHistory?) { self.access = access; self.history = history }
}

/// A text of the server: no control characters nor the ones that turn the reading order around, cut to `max` characters (unicode scalars).
public func cleanAccessText(_ text: String, max: Int) -> String {
    var out = String.UnicodeScalarView()
    var kept = 0
    for scalar in text.unicodeScalars {
        if kept >= max { break }
        let c = scalar.value
        if c < 0x20 || (0x7F...0x9F).contains(c) || (0x200B...0x200F).contains(c) || (0x202A...0x202E).contains(c) || (0x2066...0x2069).contains(c) { continue }
        out.append(scalar)
        kept += 1
    }
    return String(out)
}

private typealias AccessJson = [String: Any]

private func accessWords(_ json: AccessJson, _ key: String, _ max: Int) -> String { (json[key] as? String).map { cleanAccessText($0, max: max) } ?? "" }

private func isTrue(_ json: AccessJson, _ key: String) -> Bool {
    guard let number = json[key] as? NSNumber else { return false }
    return String(cString: number.objCType) == "c" && number.boolValue
}

private func parseAccessObject(_ body: String) -> AccessJson? {
    guard let data = body.data(using: .utf8) else { return nil }
    return (try? JSONSerialization.jsonObject(with: data)) as? AccessJson
}

/// The words of an answer, or nil when the answer is not the contract: an empty text must not be taken for "nothing to say".
public func parsePrinterAccess(_ body: String) -> PrinterAccess? {
    guard let root = parseAccessObject(body), root["schema"] as? String == printerAccessSchema else { return nil }
    var alerts: [AccessAlert] = []
    for entry in ((root["alerts"] as? [Any]) ?? []).prefix(accessMaxAlerts) {
        guard let a = entry as? AccessJson else { continue }
        let urgency = accessWords(a, "urgency", 16)
        let sound = accessWords(a, "sound", 16)
        // an urgency that is not known is not taken as calm
        alerts.append(AccessAlert(
            code: accessWords(a, "code", maxAccessCode), urgency: accessUrgencies.contains(urgency) ? urgency : "attention",
            sound: accessSounds.contains(sound) ? sound : "none", plain: accessWords(a, "plain", maxSentence), detail: accessWords(a, "detail", maxAccessName)))
    }
    let urgency = accessWords(root, "urgency", 16)
    let sound = accessWords(root, "sound", 16)
    return PrinterAccess(
        printer: accessWords(root, "printer", maxAccessName), name: accessWords(root, "name", maxAccessName), lang: accessWords(root, "lang", 8), state: accessWords(root, "state", 32),
        summary: accessWords(root, "summary", maxSentence), urgency: accessUrgencies.contains(urgency) ? urgency : "attention", sound: accessSounds.contains(sound) ? sound : "none",
        speak: accessWords(root, "speak", maxSpeak), largeText: isTrue(root, "large_text"), reviewed: isTrue(root, "translations_reviewed"), alerts: alerts)
}

/// The history of an answer, the newest first as the server sends it; nil when the answer is not the contract or has no list of events.
public func parsePrinterHistory(_ body: String) -> PrinterHistory? {
    guard let root = parseAccessObject(body), root["schema"] as? String == printerHistorySchema, let list = root["events"] as? [Any] else { return nil }
    var events: [HistoryEvent] = []
    for entry in list.prefix(historyKeptMax) {
        guard let e = entry as? AccessJson, let number = e["at_unix"] as? NSNumber, String(cString: number.objCType) != "c" else { continue }
        let at = number.doubleValue
        // an event of a kind this version does not know is not shown as another kind
        guard at.isFinite, at >= 0, let kind = e["kind"] as? String, historyKinds.contains(kind) else { continue }
        let codes = ((e["alerts"] as? [Any]) ?? []).prefix(accessMaxAlerts).compactMap { ($0 as? String).map { cleanAccessText($0, max: maxAccessCode) } }.filter { !$0.isEmpty }
        events.append(HistoryEvent(atUnix: Int(at.rounded(.down)), kind: kind, job: accessWords(e, "job_name", maxAccessName), alerts: codes))
    }
    var kept = 0
    if let number = root["kept"] as? NSNumber, String(cString: number.objCType) != "c", number.doubleValue.isFinite, number.doubleValue >= 0 { kept = Int(number.doubleValue.rounded(.down)) }
    return PrinterHistory(printer: accessWords(root, "printer", maxAccessName), kept: kept, events: events)
}

/// Whether the failure of one of the two routes is only that the server does not have them (an older server): 404 that does not say the printer is unknown, or 501 with another code than "the list is off".
public func accessMissing(status: Int, code: String) -> Bool { (status == 404 && code != "unknown_printer") || (status == 501 && code != "printers_off") }

/// The rank of an urgency: 0 calm to 3 urgent; one that is not known is taken as needing attention.
public func urgencyRank(_ urgency: String) -> Int { accessUrgencies.firstIndex(of: urgency) ?? 2 }
