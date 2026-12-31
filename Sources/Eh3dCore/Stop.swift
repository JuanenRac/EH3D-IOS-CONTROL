// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Stop.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what happened to a stop after the button was pressed, as the `outcome` of the server says it: only `stopped` is a confirmed stop; the fleet only adds that a machine still works.
// Pure rules with no clock or screen in them, so they are tested; the Android app has the same rules and both read the same test cases.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// What the server says of one stop: `stopped` (read back), `idle` (nothing to stop, nothing sent), sent and not confirmed, or one of the ways in which it did not arrive or may not have.
public enum StopKind: Sendable { case stopped, idle, sent, noAnswer, refused, notReached }

public struct StopAnswer: Equatable, Sendable {
    public let kind: StopKind
    public let evidence: String
    public let detail: String
    public init(kind: StopKind, evidence: String = "", detail: String = "") { self.kind = kind; self.evidence = evidence; self.detail = detail }
    /// The stop did not arrive or may not have: the person has to use the button of the machine.
    public var failed: Bool { kind == .noAnswer || kind == .refused || kind == .notReached }
}

/// The answer of a stop of one machine. `outcome` decides; the older `stopped` is never read. An outcome this app does not know is read as a failure. A server without `outcome` confirms nothing: the
/// stop is sent, unless it says that the controller or the printer was not reached.
public func parseStopAnswer(_ text: String) -> StopAnswer {
    guard let json = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return StopAnswer(kind: .sent) }
    func word(_ from: [String: Any], _ key: String) -> String { String(((from[key] as? String) ?? "").prefix(200)) }
    guard json["outcome"] != nil else {
        if let controller = json["controller"] as? [String: Any], let sent = controller["sent"] as? Bool, !sent { return StopAnswer(kind: .notReached, detail: word(controller, "detail")) }
        if let reached = json["printer_reached"] as? Bool, !reached { return StopAnswer(kind: .notReached, detail: word(json, "why")) }
        return StopAnswer(kind: .sent)
    }
    let kind: StopKind
    switch word(json, "outcome") {
    case "stopped": kind = .stopped
    case "idle": kind = .idle
    case "asked": kind = .sent
    case "no_answer": kind = .noAnswer
    case "refused": kind = .refused
    default: kind = .notReached
    }
    let detail = word(json, "detail")
    return StopAnswer(kind: kind, evidence: word(json, "evidence"), detail: detail.isEmpty ? word(json, "why") : detail)
}

/// Why the printer was not restarted by a release of its latch (`printer_reset: false`), maybe with no words; nil when the answer says nothing of the kind.
public func printerNotReset(_ text: String) -> String? {
    guard let json = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any], let reset = json["printer_reset"] as? Bool, !reset else { return nil }
    return String(((json["why"] as? String) ?? "").prefix(200))
}

/// The red line of a stop whose request failed: with no answer, an error of the server, another service on that address or a session that ended, the machine may still move.
public func stopFailureLine(_ machineName: String, status: Int, unauthorized: Bool, code: String, _ tr: (String) -> String) -> String? {
    unauthorized || status == 0 || status >= 500 || code == "bad_json" ? stopLostText(machineName, StopAnswer(kind: .noAnswer), tr) : nil
}

/// How long a stop may take with no answer before the screen says so.
public let slowStopMs: UInt64 = 3_000

/// The line of a stop that has had no answer for a while.
public func slowStopText(_ machineName: String, _ tr: (String) -> String) -> String {
    tr("PARADA AÚN SIN RESPUESTA: %s no ha contestado. No espere: use ya la parada física de la máquina.").replacingOccurrences(of: "%s", with: machineName)
}

/// The red line of a stop that did not arrive or may not have; nil when there is nothing to warn of.
public func stopLostText(_ machineName: String, _ answer: StopAnswer, _ tr: (String) -> String) -> String? {
    let phrase: String
    switch answer.kind {
    case .notReached: phrase = tr("PARADA NO ENTREGADA: la parada de emergencia de %s no ha llegado al controlador de la máquina. Puede seguir moviéndose o disparando: use la parada física de la máquina o córtele la corriente.")
    case .noAnswer: phrase = tr("PARADA SIN RESPUESTA: la parada de %s puede no haber llegado a la máquina. Use la parada física de la máquina.")
    case .refused: phrase = tr("PARADA NO ADMITIDA: el servidor no puede parar %s. Use la parada física de la máquina.")
    default: return nil
    }
    let text = phrase.replacingOccurrences(of: "%s", with: machineName)
    return answer.detail.isEmpty ? text : "\(text) (\(answer.detail))"
}

/// What the screen says of a note of a stop.
public func stopNoteText(_ note: StopNote, _ tr: (String) -> String) -> String {
    let phrase: String
    switch note.outcome {
    case .sent: phrase = tr("Parada enviada a %s, sin confirmar: mire la máquina.")
    case .confirmed:
        phrase = note.evidence == "simulator" ? tr("Parada confirmada en la simulación: %s. No se ha confirmado en ninguna máquina real.") : tr("Parada confirmada: %s ya no trabaja.")
    case .stillWorking: phrase = tr("%s sigue trabajando. Use la parada física de la máquina.")
    case .idle: phrase = tr("%s: el servidor no tenía nada que parar y no ha enviado ninguna orden.")
    }
    return phrase.replacingOccurrences(of: "%s", with: note.machineName)
}

public enum StopOutcome: Sendable { case sent, confirmed, stillWorking, idle }

/// The note of an answer that is no failure.
public func noteOfStop(_ machineId: String, _ machineName: String, atMs: Int64, _ answer: StopAnswer) -> StopNote {
    var note = StopNote(machineId: machineId, machineName: machineName, atMs: atMs)
    note.outcome = answer.kind == .stopped ? .confirmed : answer.kind == .idle ? .idle : .sent
    note.evidence = answer.evidence
    return note
}

/// A stop that was sent to the server: the machine, when (milliseconds of a steady clock), what the fleet has said since and, once confirmed, when.
public struct StopNote: Equatable, Sendable {
    public let machineId: String
    public let machineName: String
    public let atMs: Int64
    public var outcome: StopOutcome = .sent
    public var resolvedMs: Int64?
    public var evidence: String = ""
    public init(machineId: String, machineName: String, atMs: Int64) { self.machineId = machineId; self.machineName = machineName; self.atMs = atMs }
}

/// What the fleet says of a machine after a stop that is not confirmed: it still works, or nothing more is known. A machine that looks free, or that left the fleet, confirms nothing.
public func stopOutcome(_ machine: FleetMachine?, looked: Bool) -> StopOutcome {
    guard looked, let machine, machine.job != nil || machine.state != "idle" else { return .sent }
    return .stillWorking
}

/// The notes after a look at the fleet that was asked for at `askedMs`: only a look asked for after a stop counts for it. A note that is confirmed by the server, or that had nothing to stop, stays
/// `keepMs` on screen and goes; the others stay until the person closes them. A machine that still shows its job within `graceMs` of the stop is given that time to end it before the note says it still works.
public func followStops(_ notes: [StopNote], fleet: Fleet, askedMs: Int64, nowMs: Int64, keepMs: Int64 = 8_000, graceMs: Int64 = 3_000) -> [StopNote] {
    notes.compactMap { n -> StopNote? in
        let settled = n.outcome == .confirmed || n.outcome == .idle
        let seen = !settled && n.atMs <= askedMs ? stopOutcome(fleet.machine(n.machineId), looked: true) : n.outcome
        let outcome = (seen == .stillWorking && nowMs - n.atMs < graceMs) ? StopOutcome.sent : seen
        let resolved: Int64? = settled ? (n.resolvedMs ?? nowMs) : nil
        if let resolved, nowMs - resolved > keepMs { return nil }
        var next = n
        next.outcome = outcome
        next.resolvedMs = resolved
        return next
    }
}

/// Sends a stop and, when it did not reach the server at all (no answer, status 0), sends it once more after `pauseMs`. An answer of the server, whatever it says, is final.
public func withStopRetry(pauseMs: UInt64 = 250, _ work: () async throws -> Void) async throws {
    do { try await work() }
    catch let error as ApiError where error.status == 0 {
        try await Task.sleep(nanoseconds: pauseMs * 1_000_000)
        try await work()
    }
}

/// A stop that the server refused because the session had ended (401), kept in memory only until the person signs in again.
public struct PendingStop: Equatable {
    public let machineId: String
    public let atMs: Int64
    public let origin: String
    public init(machineId: String, atMs: Int64, origin: String = "") { self.machineId = machineId; self.atMs = atMs; self.origin = origin }
}

/// The stops to send again after signing in: only those no older than `maxAgeMs`, so a late sign-in never stops a job that was started afterwards.
public func stopsToResend(_ pending: [PendingStop], nowMs: Int64, maxAgeMs: Int64 = 120_000, origin: String = "") -> [String] {
    var seen = Set<String>()
    return pending.filter { $0.origin == origin && (0...maxAgeMs).contains(nowMs - $0.atMs) }.map { $0.machineId }.filter { seen.insert($0).inserted }
}
