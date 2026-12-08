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

public enum HoldToRun {
    public static let jogRoute = "jog"
    public static let fireRoute = "laser/test-fire"
    public static let defaultBeatMs: Int64 = 500
    public static let defaultMaxS: Int64 = 60
    /// The steps of a jog the screen offers, in mm, and the feed in mm/min; the server still holds every jog to `jog_max_mm` and `jog_max_feed`.
    public static let jogStepsMm: [Double] = [0.1, 1.0, 10.0]
    public static let jogFeed = 600.0
    /// The test fire: a short pulse at low power (1 % is the default top of the server, `test_fire_max_pct`; it refuses it with the enclosure open).
    public static let firePowerPct = 1.0
    public static let fireSeconds = 0.2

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

    public static func askBody() -> String { body(["confirm": true]) }
    public static func jogBody(axis: String, distanceMm: Double, feed: Double, hold: String) -> String { body(["axis": axis, "distance_mm": distanceMm, "feed": feed, "hold": hold]) }
    public static func fireBody(powerPct: Double, seconds: Double, hold: String) -> String { body(["power_pct": powerPct, "seconds": seconds, "hold": hold]) }
}

/// The phone's own unlock asked before an order that sets a waiting machine going again (Resume, Confirm) or changes a Bambu printer (the stop of a print is never held back).
/// On the iPhone it is the passcode, or Face ID / Touch ID when the person uses them (`deviceOwnerAuthentication`); on by default; a phone with no passcode asks nothing.
public enum PhoneLock {
    public static let askByDefault = true
    public static let switchKey = "ask_phone_lock"
    public static func needed(enabled: Bool, deviceSecure: Bool) -> Bool { enabled && deviceSecure }
}
