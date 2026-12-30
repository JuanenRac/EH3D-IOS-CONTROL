// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Schedules.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the jobs scheduled for a time of day (`/work/schedules` of EH3D-SERVER): the phone lists them and can take one away. It never makes one and never starts one: at its time the
// server only puts the job in the queue, held. The same rules as the Android app (model/Schedules.kt); both walk `schedule_cases.json`.
import Foundation

public let scheduleStates = ["pending", "firing", "queued", "missed", "failed"]

/// One scheduled job. `atS` is in seconds since 1970; `reason` says why nothing was queued (`late`, `interrupted`, `owner` or the code of a refusal).
public struct ScheduledJob: Equatable, Sendable {
    public let id: String
    public let machine: String
    public let name: String
    public let by: String
    public let atS: Int
    public let state: String
    public let reason: String
    public let job: String
}

/// `enabled` false: scheduled jobs are switched off in the server, so none of the waiting ones will be queued.
public struct ScheduleList: Equatable, Sendable {
    public let enabled: Bool
    public let items: [ScheduledJob]
}

/// The answer of `GET /work/schedules`, or nil when it is not that. One without an id cannot be taken away and is left out; a state this version does not know is `unknown`.
public func parseSchedules(_ body: String) -> ScheduleList? {
    guard let root = (try? JSONSerialization.jsonObject(with: Data(body.utf8))) as? [String: Any], let list = root["items"] as? [Any] else { return nil }
    let items = list.compactMap { value -> ScheduledJob? in
        guard let entry = value as? [String: Any], let id = entry["id"] as? String, !id.isEmpty else { return nil }
        func word(_ key: String) -> String { cleanPrinterText(entry[key] as? String ?? "") }
        let state = word("state")
        return ScheduledJob(id: id, machine: word("machine"), name: word("name"), by: word("by"), atS: (entry["at"] as? NSNumber)?.intValue ?? 0,
                            state: scheduleStates.contains(state) ? state : "unknown", reason: word("reason"), job: word("job"))
    }
    return ScheduleList(enabled: (root["enabled"] as? Bool) ?? false, items: items)
}

/// Taking one away is offered to an operator, and not while its job is being made; the server decides again.
public func mayRemoveSchedule(operator canOperate: Bool, _ item: ScheduledJob) -> Bool { canOperate && item.state != "firing" }

/// The state as the key of the tables of languages.
public func scheduleStateSentence(_ state: String) -> String {
    switch state {
    case "pending": return "Esperando su hora"
    case "firing": return "Poniéndose en la cola"
    case "queued": return "En la cola, retenido"
    case "missed": return "Se perdió su hora"
    case "failed": return "No se pudo poner en la cola"
    default: return "desconocido"
    }
}

/// Why nothing was queued, as the key of the tables of languages; nil when `reason` is a code of the server, which has its own sentence.
public func scheduleReasonSentence(_ reason: String) -> String? {
    switch reason {
    case "late": return "Su hora pasó sin que el servidor pudiera ponerlo en la cola."
    case "interrupted": return "El servidor se paró mientras lo ponía en la cola."
    case "owner": return "Quien lo programó ya no puede preparar trabajos."
    default: return nil
    }
}
