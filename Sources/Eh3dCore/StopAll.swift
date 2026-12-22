// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/StopAll.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the report of the stop of every machine (`POST /stop-all`): how each machine ended, as the server says it. Nothing is called stopped unless the server says `stopped`,
// and an outcome this app does not know is read as a failure. Pure rules with no screen in them, so they are tested; the Android app has the same rules.
import Foundation

/// One machine of the report.
public struct MachineStop: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let outcome: String
    public let evidence: String
    public let detail: String
    /// True when the person has nothing to do about this machine: it ended, or the server had no work on it.
    public var fine: Bool { outcome == "stopped" || outcome == "idle" }
}

public struct StopAllReport: Equatable, Sendable {
    public let machines: [MachineStop]
    public var needsAttention: Bool { machines.contains { !$0.fine } }
}

private let stopOutcomes: Set<String> = ["stopped", "idle", "asked", "not_reached", "refused", "error", "no_answer"]

/// The report of the server, or nil when the text is not one.
public func parseStopAll(_ text: String) -> StopAllReport? {
    guard let root = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any], let list = root["machines"] as? [[String: Any]] else { return nil }
    var out: [MachineStop] = []
    for m in list {
        guard let id = m["id"] as? String else { return nil }
        let name = (m["name"] as? String) ?? ""
        let outcome = (m["outcome"] as? String) ?? ""
        out.append(MachineStop(id: id, name: name.isEmpty ? id : name, outcome: stopOutcomes.contains(outcome) ? outcome : "error",
                               evidence: (m["evidence"] as? String) ?? "", detail: (m["detail"] as? String) ?? ""))
    }
    return StopAllReport(machines: out)
}

/// What the screen says of one machine.
public func stopWord(_ machine: MachineStop, _ tr: (String) -> String) -> String {
    switch machine.outcome {
    case "stopped": return machine.evidence == "simulator" ? tr("Detenida (solo en la simulación)") : tr("Detenida (confirmado)")
    case "idle": return tr("Sin trabajo en marcha según el servidor")
    case "asked": return tr("Parada pedida, sin confirmar")
    case "not_reached": return tr("La orden NO ha llegado a la máquina")
    case "refused": return tr("El servidor no puede parar esta máquina")
    case "no_answer": return tr("Sin respuesta a tiempo")
    default: return tr("La parada ha fallado")
    }
}
