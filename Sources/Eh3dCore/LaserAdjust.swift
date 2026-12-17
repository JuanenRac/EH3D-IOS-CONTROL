// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/LaserAdjust.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the live adjustment of a laser job that runs or is held (`POST /work/machines/{id}/laser/adjust`, docs/MACHINE_PLUGINS.md and docs/CLIENT_SYNC.md of EH3D-SERVER): what the
// machine says about it (`detail.live_adjust`), the whole percents a person may type and the answer. The bounds are the ones the server gives and nothing is sent outside them; the server decides in
// the end (`422 laser_adjust_limit`). The phone has a ceiling of its own that is lower than the server's: it never asks for more power than was planned (100 %) nor for a slower head (100 %), because
// both burn more; raising the power or slowing the head is done in EH3D-STUDIO. The Android app has the same file (model/LaserAdjust.kt). Simulator only: nothing was tried on a laser.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// The lowest and the highest whole percent of one value.
public struct AdjustBound: Equatable, Sendable {
    public let min: Int
    public let max: Int
    public init(_ min: Int, _ max: Int) { self.min = min; self.max = max }
}

/// What a laser machine says about adjusting the job that runs on it: `enabled` is `laser_live_adjust` in server.cfg; `job`, `powerPct` and `speedPct` are the active job and what it is set to now;
/// `power` and `speed` are the bounds in force (nil when there is no job or the server did not say).
public struct LiveAdjust: Equatable, Sendable {
    public let enabled: Bool
    public let job: String
    public let powerPct: Int?
    public let speedPct: Int?
    public let power: AdjustBound?
    public let speed: AdjustBound?

    public static let floor = 10
    public static let ceil = 200
    /// The ceiling the phone keeps for itself: the power as planned and the speed as planned, never more power or a slower head.
    public static let phonePowerMax = 100
    public static let phoneSpeedMin = 100

    public init(enabled: Bool, job: String, powerPct: Int?, speedPct: Int?, power: AdjustBound?, speed: AdjustBound?) {
        self.enabled = enabled; self.job = job; self.powerPct = powerPct; self.speedPct = speedPct; self.power = power; self.speed = speed
    }

    /// The phone offers the adjustment only while the server has it on and a job is active.
    public var offered: Bool { enabled && !job.isEmpty && (power != nil || speed != nil) }

    private static func isBoolean(_ number: NSNumber) -> Bool { String(cString: number.objCType) == "c" }

    private static func number(_ any: Any?) -> Double? {
        guard let value = any as? NSNumber, !isBoolean(value) else { return nil }
        let d = value.doubleValue
        return d.isFinite ? d : nil
    }

    private static func whole(_ any: Any?) -> Int? { number(any).map { Int($0.rounded()) } }

    private static func bound(_ json: [String: Any]?) -> AdjustBound? {
        guard let json, let min = number(json["min"]), let max = number(json["max"]), min <= max else { return nil }
        let low = Swift.max(Int(min.rounded(.up)), floor)
        let high = Swift.min(Int(max.rounded(.down)), ceil)
        return low > high ? nil : AdjustBound(low, high)
    }

    /// `detail.live_adjust` of a machine; nil when the machine says nothing about it (a server from before the adjustment).
    public static func from(detail: [String: Any]?) -> LiveAdjust? {
        guard let live = detail?["live_adjust"] as? [String: Any] else { return nil }
        let bounds = live["bounds"] as? [String: Any]
        let now = live["now"] as? [String: Any]
        var enabled = false
        if let flag = live["enabled"] as? NSNumber, isBoolean(flag) { enabled = flag.boolValue }
        return LiveAdjust(enabled: enabled, job: (live["job"] as? String) ?? "", powerPct: whole(now?["power_pct"]), speedPct: whole(now?["speed_pct"]),
                          power: bound(bounds?["power_pct"] as? [String: Any]), speed: bound(bounds?["speed_pct"] as? [String: Any]))
    }

    /// A whole percent as a person typed it (digits only), else nil.
    public static func percent(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.count > 3 || !trimmed.allSatisfy({ $0 >= "0" && $0 <= "9" }) { return nil }
        return Int(trimmed)
    }

    /// What the answer of the server says was applied; a text that is not an adjustment is nil.
    public static func parseAnswer(_ body: String) -> Adjusted? {
        guard let data = body.data(using: .utf8), let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let job = root["job"] as? String else { return nil }
        return Adjusted(job: job, powerPct: whole(root["power_pct"]), speedPct: whole(root["speed_pct"]), appliedTo: (root["applied_to"] as? String) ?? "")
    }
}

/// What the server answered to an adjustment.
public struct Adjusted: Equatable, Sendable {
    public let job: String
    public let powerPct: Int?
    public let speedPct: Int?
    public let appliedTo: String
    public init(job: String, powerPct: Int?, speedPct: Int?, appliedTo: String) { self.job = job; self.powerPct = powerPct; self.speedPct = speedPct; self.appliedTo = appliedTo }
}

/// What became of the percents a person typed.
public enum AdjustCheck: Equatable, Sendable {
    /// Both texts are empty.
    case empty
    /// One of the values is not a whole number, or is below or above what is allowed (`field` is `power` or `speed`).
    case refused(field: String, problem: String)
    /// The body to send: only the values a person typed.
    case ready(body: String)
}

/// Checks what a person typed against the bounds the server gave and the ceiling of the phone; nothing outside them is ever sent.
public func checkAdjust(power powerText: String, speed speedText: String, live: LiveAdjust) -> AdjustCheck {
    let wantsPower = !powerText.trimmingCharacters(in: .whitespaces).isEmpty
    let wantsSpeed = !speedText.trimmingCharacters(in: .whitespaces).isEmpty
    if !wantsPower && !wantsSpeed { return .empty }
    var fields: [String: Int] = [:]
    if wantsPower {
        guard let bound = live.power else { return .refused(field: "power", problem: "no_bounds") }
        guard let value = LiveAdjust.percent(powerText) else { return .refused(field: "power", problem: "not_whole") }
        if value < bound.min { return .refused(field: "power", problem: "below") }
        if value > Swift.min(bound.max, LiveAdjust.phonePowerMax) { return .refused(field: "power", problem: "above") }
        fields["power_pct"] = value
    }
    if wantsSpeed {
        guard let bound = live.speed else { return .refused(field: "speed", problem: "no_bounds") }
        guard let value = LiveAdjust.percent(speedText) else { return .refused(field: "speed", problem: "not_whole") }
        if value < Swift.max(bound.min, LiveAdjust.phoneSpeedMin) { return .refused(field: "speed", problem: "below") }
        if value > bound.max { return .refused(field: "speed", problem: "above") }
        fields["speed_pct"] = value
    }
    let data = (try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])) ?? Data("{}".utf8)
    return .ready(body: String(decoding: data, as: UTF8.self))
}
