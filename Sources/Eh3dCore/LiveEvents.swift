// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/LiveEvents.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// The live events of the server: an event only says that something changed, so the app asks the server again (what it shows always comes from those questions). Polling never stops: it is the fallback.
// Pure rules with no clock or screen in them; the Android app has the same ones and both read `live_cases.json`.
import Foundation

/// The streams of events of the server: the jobs of the machines (websocket) and the feed of the work queue, machines, projects and notifications (server-sent events).
public enum LiveKind: CaseIterable, Sendable {
    case jobs, feed
    public var path: String { self == .jobs ? "/events" : "/events/stream" }
}

/// One event of a stream of server-sent events.
public struct SseEvent: Equatable, Sendable {
    public let name: String
    public let data: String
}

/// Reads a stream of server-sent events line by line; an event is told when the blank line that closes it arrives.
public struct SseParser: Sendable {
    private var name = ""
    private var data = ""
    private var has = false
    private static let mostData = 1024 * 1024

    public init() {}

    public mutating func feed(_ raw: String) -> SseEvent? {
        var line = Substring(raw)
        if line.unicodeScalars.last == "\r" { line = Substring(line.unicodeScalars.dropLast()) }
        if line.isEmpty {
            let event = has ? SseEvent(name: name.isEmpty ? "message" : name, data: data) : nil
            name = ""; data = ""; has = false
            return event
        }
        if line.hasPrefix(":") { return nil }   // a comment: the server is alive
        let colon = line.firstIndex(of: ":")
        let field = colon.map { String(line[..<$0]) } ?? String(line)
        var value = colon.map { String(line[line.index(after: $0)...]) } ?? ""
        if value.hasPrefix(" ") { value.removeFirst() }
        if field == "event" { name = value }
        if field == "data" && data.utf8.count < SseParser.mostData { if has { data += "\n" }; data += value; has = true }
        return nil
    }
}

public enum LiveRules {
    /// The server sends a ping every 30 seconds; a stream silent for this long is dead and is opened again.
    public static let silenceS: TimeInterval = 100
    /// The pace of the questions while both streams are up.
    public static let pollWhileLiveMs = 3_000
    /// Events that come one after another make one question, not one each.
    public static let leastMs = 500
    public static let stepMs = 250
    private static let waits = [1_000, 2_000, 5_000, 10_000, 30_000]

    /// The wait before a stream is opened again, or nil when this server does not have it. `status` is the HTTP status of a refusal, 0 when there was no answer.
    public static func reconnectMs(failures: Int, status: Int) -> Int? {
        switch status {
        case 404, 405, 501: return nil
        case 429: return waits[waits.count - 1]
        default: return waits[min(max(failures - 1, 0), waits.count - 1)]
        }
    }

    /// The wait between two questions: slower only while both streams are up and the normal pace is faster than that.
    public static func paceMs(streamsUp: Int, normalMs: Int) -> Int { streamsUp >= 2 ? max(normalMs, pollWhileLiveMs) : normalMs }

    public static func due(waitedMs: Int, paceMs: Int, changed: Bool) -> Bool { waitedMs >= paceMs || (changed && waitedMs >= leastMs) }
}

/// What a stream says while it is kept open.
public enum LiveSignal: Sendable { case up, down, change }

/// Keeps one stream open: `listen` opens it and calls its argument for every message until the stream ends. It is opened again after a growing wait, until the task is cancelled or the server says it has
/// no such stream. `tell` hears `up` with the first message, `change` for every message and once when a stream that was up is lost, and `down`.
public func keepListening(_ listen: (@escaping () async -> Void) async throws -> Void, tell: @escaping (LiveSignal) async -> Void, pause: (Int) async -> Void) async {
    final class State { var failures = 0; var up = false }
    let state = State()
    while !Task.isCancelled {
        var status = 0
        do {
            try await listen {
                state.failures = 0
                if !state.up { state.up = true; await tell(.up) }
                await tell(.change)
            }
        }
        catch let refused as ApiError { status = refused.status }
        catch {}
        if state.up { state.up = false; await tell(.down); await tell(.change) }
        state.failures += 1
        guard let wait = LiveRules.reconnectMs(failures: state.failures, status: status), !Task.isCancelled else { return }
        await pause(wait)
    }
}
