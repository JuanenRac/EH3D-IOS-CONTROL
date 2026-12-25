// EH3D-IOS-CONTROL - the hold-to-run button of a jog of a CNC machine and of the test fire of a laser (the port of the Android app's model/HoldToRun.kt): the person confirms apart,
// the server gives a hold (`POST /work/machines/{id}/hold`), the phone beats it while the finger is on the button and lets it go when the finger leaves; the jog or the fire
// names the hold. When the beats stop or after the longest time the server allows, the hold ends by itself and the server stops the machine. Pure: tested without a phone.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import Foundation

/// A hold the server gave: its id, how often it must be beaten at least and how long it may last at the most.
public struct HoldTicket: Equatable, Sendable {
    public let hold: String
    public let beatMs: Int64
    public let maxS: Int64
    public init(hold: String, beatMs: Int64, maxS: Int64) { self.hold = hold; self.beatMs = beatMs; self.maxS = maxS }
}

/// The settings of the hold-to-run of this phone (the port of the Android app's `HoldSettings`): the three steps of a jog (mm), its feed (mm/min) and the power (%) and
/// length (s) of a test fire. The defaults are 0.1 / 1 / 10 mm, 600 mm/min and 1 % for 0.2 s; the server still holds every jog and fire to its own tops.
public struct HoldSettings: Equatable, Sendable {
    public var stepsMm: [Double]
    public var feed: Double
    public var firePct: Double
    public var fireSeconds: Double
    public init(stepsMm: [Double] = [0.1, 1.0, 10.0], feed: Double = 600.0, firePct: Double = 1.0, fireSeconds: Double = 0.2) {
        self.stepsMm = stepsMm; self.feed = feed; self.firePct = firePct; self.fireSeconds = fireSeconds
    }

    public static let keySteps = "hold_jog_steps_mm"
    public static let keyFeed = "hold_jog_feed"
    public static let keyFirePct = "hold_fire_pct"
    public static let keyFireSeconds = "hold_fire_seconds"

    /// Three steps of 0.001 to 1000 mm, a feed of 1 to 30000 mm/min, a power of 0.1 to 100 % and 0.01 to 10 s.
    public func valid() -> Bool {
        stepsMm.count == 3 && stepsMm.allSatisfy { $0.isFinite && (0.001...1000).contains($0) } && feed.isFinite && (1...30000).contains(feed)
            && firePct.isFinite && (0.1...100).contains(firePct) && fireSeconds.isFinite && (0.01...10).contains(fireSeconds)
    }

    /// The steps as the person writes them: `0.1, 1, 10`.
    public func stepsText() -> String { stepsMm.map(HoldSettings.number).joined(separator: ", ") }

    /// A number as it is shown: no `.0` at the end of a whole one.
    public static func number(_ v: Double) -> String { v == v.rounded() && abs(v) < 1e9 ? String(Int64(v)) : String(v) }

    /// A number the person wrote, with a point or a comma as the decimal mark.
    public static func parseNumber(_ text: String) -> Double? {
        guard let v = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")), v.isFinite else { return nil }
        return v
    }

    /// Three steps written with `;`, spaces or `, ` between them (a lone comma inside a number is its decimal mark: `0,1; 1; 10`).
    public static func parseSteps(_ text: String) -> [Double]? {
        let parts: [String]
        if text.contains(";") { parts = text.components(separatedBy: ";") }
        else { parts = text.replacingOccurrences(of: ", ", with: " ").components(separatedBy: .whitespaces) }
        var values: [Double] = []
        for part in parts.map({ $0.trimmingCharacters(in: .whitespaces) }) where !part.isEmpty {
            guard let v = parseNumber(part) else { return nil }
            values.append(v)
        }
        return values.count == 3 ? values : nil
    }

    /// The settings the person wrote, or nil when one is not a number or is out of its range.
    public static func of(steps: String, feed: String, firePct: String, fireSeconds: String) -> HoldSettings? {
        guard let s = parseSteps(steps), let f = parseNumber(feed), let p = parseNumber(firePct), let t = parseNumber(fireSeconds) else { return nil }
        let made = HoldSettings(stepsMm: s, feed: f, firePct: p, fireSeconds: t)
        return made.valid() ? made : nil
    }

    /// The settings kept on the phone; a value that is missing or not valid gives the defaults.
    public static func read(_ get: (String) -> String?) -> HoldSettings {
        let d = HoldSettings()
        let kept = HoldSettings(
            stepsMm: get(keySteps).flatMap(parseSteps) ?? d.stepsMm,
            feed: get(keyFeed).flatMap(parseNumber) ?? d.feed,
            firePct: get(keyFirePct).flatMap(parseNumber) ?? d.firePct,
            fireSeconds: get(keyFireSeconds).flatMap(parseNumber) ?? d.fireSeconds)
        return kept.valid() ? kept : d
    }

    /// The pairs to keep on the phone.
    public static func pairs(_ s: HoldSettings) -> [(String, String)] {
        [(keySteps, s.stepsMm.map(number).joined(separator: "; ")), (keyFeed, number(s.feed)), (keyFirePct, number(s.firePct)), (keyFireSeconds, number(s.fireSeconds))]
    }
}

public enum HoldToRun {
    public static let jogRoute = "jog"
    public static let fireRoute = "laser/test-fire"
    public static let defaultBeatMs: Int64 = 500
    public static let defaultMaxS: Int64 = 60
    /// The steps of a jog the screen offers by default, in mm, and the feed in mm/min (settings of the app, `HoldSettings`); the server still holds every jog to its tops.
    public static let jogStepsMm: [Double] = HoldSettings().stepsMm
    public static let jogFeed = HoldSettings().feed
    /// The test fire by default: a short pulse at low power (1 % is the default top of the server, `test_fire_max_pct`; it refuses it with the enclosure open).
    public static let firePowerPct = HoldSettings().firePct
    public static let fireSeconds = HoldSettings().fireSeconds

    public static func jogs(_ plugin: String) -> Bool { plugin == "cnc" }
    public static func fires(_ plugin: String) -> Bool { plugin == "laser" }

    /// The answer of `POST .../hold`; nil when it is not one. The beat is kept within 100 to 2000 ms and the longest time within 5 to 600 s.
    public static func parseTicket(_ text: String) -> HoldTicket? {
        guard let data = text.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let hold = o["hold"] as? String, !hold.isEmpty else { return nil }
        let beat = (o["beat_ms"] as? NSNumber)?.int64Value ?? defaultBeatMs
        let longest = (o["max_s"] as? NSNumber)?.int64Value ?? defaultMaxS
        return HoldTicket(hold: hold, beatMs: min(max(beat, 100), 2000), maxS: min(max(longest, 5), 600))
    }

    /// How often the phone beats: twice in each window of the server, so one beat lost on the network does not end the hold.
    public static func beatEveryMs(_ ticket: HoldTicket) -> Int64 { max(ticket.beatMs / 2, 50) }

    /// Whether the hold has lived as long as the server allows.
    public static func overdue(_ ticket: HoldTicket, startedMs: Int64, nowMs: Int64) -> Bool { nowMs - startedMs >= ticket.maxS * 1000 }

    private static func body(_ pairs: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: pairs, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    /// The answer of `GET /auth/motion-unlock`: false only when the server says that moving by hand is switched off (`hand_motion_enabled`); a server that does not say has no such switch.
    public static func parseEnabled(_ text: String) -> Bool {
        let o = text.data(using: .utf8).flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
        return (o?["enabled"] as? Bool) ?? true
    }

    public static func askBody() -> String { body(["confirm": true]) }
    public static func jogBody(axis: String, distanceMm: Double, feed: Double, hold: String) -> String { body(["axis": axis, "distance_mm": distanceMm, "feed": feed, "hold": hold]) }
    public static func fireBody(powerPct: Double, seconds: Double, hold: String) -> String { body(["power_pct": powerPct, "seconds": seconds, "hold": hold]) }
}

/// What happens with an order behind the phone's own lock: it runs at once, it waits for the unlock, or (a phone with no passcode) it waits for a confirmation on the screen.
public enum LockGate: String, Sendable { case run, ask, confirm }

/// The phone's own unlock asked before what releases a stop latch, moves a machine by hand, test-fires a laser, changes a setting of safety or orders a Bambu printer. On the iPhone it is the
/// passcode, or Face ID / Touch ID when the person uses them (`deviceOwnerAuthentication`). On by default, and switching it off asks for it too. A phone with no passcode is warned and asked to confirm on
/// the screen instead. A stop is never asked.
public enum PhoneLock {
    public static let askByDefault = true
    public static let switchKey = "ask_phone_lock"
    public static func gate(enabled: Bool, deviceSecure: Bool) -> LockGate { !enabled ? .run : deviceSecure ? .ask : .confirm }
}
