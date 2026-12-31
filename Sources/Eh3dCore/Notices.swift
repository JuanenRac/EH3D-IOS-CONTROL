// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Notices.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the notices the server keeps (`GET /notifications`, `POST /notifications/read`). Pure rules, the same as the Android app (model/Notices.kt); both read `notice_cases.json`.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// One notice of the server: what happened to a job, and whether this person has read it. `at` is in seconds since 1970.
public struct ServerNotice: Equatable, Sendable {
    public let id: Int
    public let at: Int
    public let kind: String
    public let name: String
    public let machine: String
    public var read: Bool
    /// False only for a switching off of heaters that the printer did not take.
    public let sent: Bool
    public init(id: Int, at: Int, kind: String, name: String, machine: String, read: Bool, sent: Bool = true) {
        self.id = id; self.at = at; self.kind = kind; self.name = name; self.machine = machine; self.read = read; self.sent = sent
    }
}

/// What the page of the notices holds. `absent`: the server has no such list, or this login may not read it.
public struct NoticeList: Equatable, Sendable {
    public var items: [ServerNotice]
    public var loaded: Bool
    public var absent: Bool
    public init(items: [ServerNotice] = [], loaded: Bool = false, absent: Bool = false) { self.items = items; self.loaded = loaded; self.absent = absent }
    public var unread: [Int] { items.filter { !$0.read }.map { $0.id } }

    public func markedRead(_ ids: [Int]) -> NoticeList {
        var next = self
        next.items = items.map { item in
            var changed = item
            if ids.contains(item.id) { changed.read = true }
            return changed
        }
        return next
    }
}

/// The notices of an answer of `GET /notifications`, or nil when it is not that. A notice with no id cannot be marked and is left out.
public func parseNotices(_ text: String) -> [ServerNotice]? {
    guard let top = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any], let list = top["notifications"] as? [Any] else { return nil }
    return list.compactMap { value -> ServerNotice? in
        guard let entry = value as? [String: Any], let id = (entry["id"] as? NSNumber)?.intValue, id > 0 else { return nil }
        let data = (entry["data"] as? [String: Any]) ?? [:]
        return ServerNotice(id: id, at: (entry["at"] as? NSNumber)?.intValue ?? 0, kind: (entry["kind"] as? String) ?? "",
                            name: (data["name"] as? String) ?? "", machine: (data["machine"] as? String) ?? "", read: (entry["read"] as? Bool) ?? false,
                            sent: (data["sent"] as? Bool) ?? true)
    }
}

/// The body of `POST /notifications/read`: only the notices that were on the screen, never "all", so one that arrived meanwhile stays unread.
public func readNoticesBody(_ ids: [Int]) -> String {
    "{\"ids\":[\(ids.map(String.init).joined(separator: ","))]}"
}

/// The sentence of a kind of notice, as the key of the tables of languages (the server writes its title in English only).
public func noticeSentence(_ kind: String, sent: Bool = true) -> String {
    switch kind {
    case "printer.heaters_off": return sent ? "Un calentador que quedó encendido se ha apagado." : "No se ha podido apagar un calentador que quedó encendido: revise la impresora."
    case "job.waiting": return "Un trabajo espera al operario."
    case "job.done": return "Un trabajo ha terminado."
    case "job.failed": return "Un trabajo ha fallado."
    case "job.cancelled": return "La máquina ha detenido un trabajo."
    case "job.paused": return "Un trabajo está en pausa."
    case "node.certificate_changed": return "El certificado de un nodo ha cambiado: revisa EH3D-STUDIO."
    case "schedule.queued": return "Un trabajo programado está en la cola, retenido: no se ha iniciado."
    case "schedule.missed": return "Un trabajo programado se ha perdido: pasó su hora."
    case "schedule.failed": return "Un trabajo programado no se pudo poner en la cola."
    default: return "El servidor tiene un aviso."
    }
}
