// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/RestartWaiting.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - a restart of the server that waits for a person (`restart` of `GET /updates`, confirmed with `POST /updates/restart`). Pure rules; the Android app has the same ones.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public struct RestartJob: Equatable, Sendable {
    public let id: String
    public let machine: String
    public let name: String
    public let state: String
}

/// `why` is `damaged` or `old`; `markJobs` and `markAgeS` are what the last word about the jobs said and how long ago; `jobsKnown` false: any job may be running.
public struct RestartWaiting: Equatable, Sendable {
    public let id: String
    public let why: String
    public let markJobs: Int?
    public let markAgeS: Int?
    public let jobsKnown: Bool
    public let jobs: [RestartJob]
    public let loginsEnd: Bool
}

/// The restart that waits, or nil when none does (or the answer says none). What the answer does not say counts for the worse: the jobs unknown, the logins ended.
public func parseRestartWaiting(_ updatesAnswer: String) -> RestartWaiting? {
    guard let top = (try? JSONSerialization.jsonObject(with: Data(updatesAnswer.utf8))) as? [String: Any], let restart = top["restart"] as? [String: Any],
          let id = restart["id"] as? String, !id.isEmpty else { return nil }
    let discards = (restart["discards"] as? [String: Any]) ?? [:]
    let jobs = ((discards["jobs"] as? [Any]) ?? []).compactMap { value -> RestartJob? in
        guard let job = value as? [String: Any], let jobId = job["id"] as? String, !jobId.isEmpty else { return nil }
        return RestartJob(id: jobId, machine: (job["machine"] as? String) ?? "", name: (job["name"] as? String) ?? "", state: (job["state"] as? String) ?? "")
    }
    return RestartWaiting(id: id, why: (restart["why"] as? String) == "old" ? "old" : "damaged",
                          markJobs: (restart["mark_jobs"] as? NSNumber)?.intValue, markAgeS: (restart["mark_age_s"] as? NSNumber)?.intValue,
                          jobsKnown: (discards["jobs_known"] as? Bool) ?? false, jobs: jobs, loginsEnd: (discards["logins_end"] as? Bool) ?? true)
}

/// The body of the confirmation: the restart and the jobs that were on the screen, so the server refuses when there is another one.
public func restartBody(_ shown: RestartWaiting) -> String {
    let body: [String: Any] = ["id": shown.id, "jobs": shown.jobs.map { $0.id }, "confirm": true]
    let data = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data()
    return String(decoding: data, as: UTF8.self)
}
