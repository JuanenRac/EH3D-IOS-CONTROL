// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/WorkChecks.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what a person has to know of a job of a CAM, CNC or board station before trusting it: a program that was not compared with the travel of the machine (`travel_check` is
// `off` or `partial`) and a check of a board that asked for rules looser than the ones of the machine (`rules_looser`), so a `pass` is only a pass by the rules of the request. Read from the view
// of `GET /work/jobs/{id}`. Pure rules with no screen in them, so they are tested; the Android app has the same rules.
import Foundation

/// `travel` is empty (nothing to say), `off` or `partial`; `looser` are the names of the loosened rules; `passed` is true when the verdict is `pass`.
public struct WorkCheck: Equatable, Sendable {
    public let travel: String
    public let looser: [String]
    public let passed: Bool
    public init(travel: String = "", looser: [String] = [], passed: Bool = false) {
        self.travel = travel
        self.looser = looser
        self.passed = passed
    }
    public var warns: Bool { !travel.isEmpty || !looser.isEmpty }
}

public enum WorkChecks {
    /// The plugins whose jobs carry one of the two answers.
    private static let plugins: Set<String> = ["cam", "cnc", "pcb", "gerber"]
    /// The plugins that check a board: their finished check is still worth reading.
    private static let boardPlugins: Set<String> = ["pcb", "gerber"]
    /// As many active jobs as the card of a machine shows.
    private static let shown = 5

    /// The check of a job from the text of `GET /work/jobs/{id}`, or nil when the text is not one. A travel word that is not known is read as `partial`: it is not `on`.
    public static func parse(_ text: String) -> WorkCheck? {
        guard let job = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return nil }
        guard let view = job["view"] as? [String: Any] else { return WorkCheck() }
        let word = (view["travel_check"] as? String) ?? ""
        let travel = word.isEmpty || word == "on" ? "" : word == "off" ? "off" : "partial"
        let looser = ((view["rules_looser"] as? [Any]) ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty }
        return WorkCheck(travel: travel, looser: looser, passed: (view["verdict"] as? String) == "pass")
    }

    /// The last finished check of a board station, or nil; the list of the server has the newest first.
    public static func lastCheck(_ jobs: [WorkJob], machineId: String) -> WorkJob? {
        jobs.first { $0.machine == machineId && $0.state == "done" && boardPlugins.contains($0.plugin) }
    }

    /// The jobs of a machine whose view is worth asking for: the active ones the card shows and the last finished check of a board.
    public static func wanted(_ jobs: [WorkJob], machineId: String) -> [WorkJob] {
        let active = MachineSafety.activeJobs(jobs, machineId: machineId).prefix(shown).filter { plugins.contains($0.plugin) }
        return Array(active) + [lastCheck(jobs, machineId: machineId)].compactMap { $0 }
    }

    /// The warnings of a check in the words of the screen; empty when there is nothing to say.
    public static func lines(_ check: WorkCheck, _ tr: (String) -> String) -> [String] {
        var out: [String] = []
        if check.travel == "off" { out.append(tr("Programa hecho sin recorrido configurado en la máquina: no se ha comprobado que quepa en X ni en Y.")) }
        if check.travel == "partial" { out.append(tr("La máquina no tiene configurados los dos recorridos: no se ha comprobado que el programa quepa en los dos ejes.")) }
        if !check.looser.isEmpty {
            let text = check.passed ? tr("Aprobada solo según las reglas de la petición, menos exigentes que las de la máquina: %s")
                : tr("La petición puso reglas menos exigentes que las de la máquina: %s")
            out.append(text.replacingOccurrences(of: "%s", with: check.looser.joined(separator: ", ")))
        }
        return out
    }
}
