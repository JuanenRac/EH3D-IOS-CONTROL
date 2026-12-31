// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Freshness.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what the screen may still show as current, and what the notices tell of the machines of the plugins.
// Pure rules with no clock or screen in them, so they are tested; the Android app has the same rules.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.

/// Seconds without a good answer after which the data is old even though nothing has failed.
public let quietStaleS: Int64 = 15
/// Seconds without a new picture after which the camera is said to be stopped.
public let videoStallS: Int64 = 3
/// Seconds after which a reading of the head is no longer told as current.
public let readingOldS: Int64 = 10

/// Seconds the camera has been without a new picture, or nil while it is live (or never gave one). `cut`: the stream has ended.
public func stalledVideoS(lastFrameMs: Int64, nowMs: Int64, cut: Bool) -> Int64? {
    if lastFrameMs <= 0 { return nil }
    let s = max((nowMs - lastFrameMs) / 1000, 0)
    return cut || s >= videoStallS ? s : nil
}

/// True when a reading may not be shown as current: the last request for it failed, or it has some seconds.
public func readingIsOld(readAtMs: Int64, failed: Bool, nowMs: Int64) -> Bool { failed || nowMs - readAtMs >= readingOldS * 1000 }

/// Whether a refusal of the lists of the plugins means that there is nothing to list; with any other the list that was known stays.
public func pluginListGone(status: Int) -> Bool { status == 403 || status == 404 || status == 501 }

/// The state of the jobs of the queue and of the machines of the plugins, as their notices compare them.
public func workStates(jobs: [WorkJob], machines: [WorkMachine]) -> [String: String] {
    var out: [String: String] = [:]
    for job in jobs { out["job:" + job.id] = job.state }
    for m in machines { out["machine:" + m.id] = m.interlocks.contains(.alarm) || m.state == "emergency" || m.state == "error" ? "alarm" : "ok" }
    return out
}

/// A job that ended or failed and a machine that went into alarm since `before`; nothing when there was nothing to compare with.
public func workNotices(before: [String: String], jobs: [WorkJob], machines: [WorkMachine]) -> [Notice] {
    if before.isEmpty { return [] }
    let now = workStates(jobs: jobs, machines: machines)
    var out: [Notice] = []
    for job in jobs {
        guard let was = before["job:" + job.id], was != job.state, !["done", "failed", "cancelled"].contains(was) else { continue }
        let kind: NoticeKind
        switch job.state {
        case "done", "cancelled": kind = .ended
        case "failed": kind = .failed
        default: continue
        }
        out.append(Notice(machineId: job.id, machineName: machines.first { $0.id == job.machine }?.name ?? job.machine, kind: kind))
    }
    for m in machines where before["machine:" + m.id] == "ok" && now["machine:" + m.id] == "alarm" {
        out.append(Notice(machineId: m.id, machineName: m.name, kind: .alarm))
    }
    return out
}
