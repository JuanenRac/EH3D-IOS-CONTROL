// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/CncPosition.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - where a CNC machine of the server is (`GET /work/machines/{id}/position`), read only: the phone shows it and has no way to move anything through it. What the machine did not say is
// nil, never zero, and a text is cleaned like the texts of the printers. The same rules as the position card of EH3D-STUDIO; the Android app has the same file (model/CncPosition.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// A point of the machine in millimetres; an axis the machine did not say is nil.
public struct Xyz: Equatable, Sendable {
    public let x: Double?
    public let y: Double?
    public let z: Double?
    public init(_ x: Double?, _ y: Double?, _ z: Double?) { self.x = x; self.y = y; self.z = z }
}

/// The position of a CNC machine in its own coordinates and in those of the work, with its state, the speed of the spindle and the overrides in percent.
public struct CncPosition: Equatable, Sendable {
    public let machine: Xyz
    public let work: Xyz
    public let state: String
    public let spindleRpm: Double?
    public let feedPct: Double?
    public let rapidPct: Double?
    public let spindlePct: Double?
    public let latched: Bool

    public init(machine: Xyz, work: Xyz, state: String, spindleRpm: Double?, feedPct: Double?, rapidPct: Double?, spindlePct: Double?, latched: Bool) {
        self.machine = machine; self.work = work; self.state = state; self.spindleRpm = spindleRpm
        self.feedPct = feedPct; self.rapidPct = rapidPct; self.spindlePct = spindlePct; self.latched = latched
    }

    private static func isBoolean(_ number: NSNumber) -> Bool { String(cString: number.objCType) == "c" }

    /// A JSON number (not a text, not a boolean) that is finite; nil for anything else.
    private static func number(_ any: Any?) -> Double? {
        guard let value = any as? NSNumber, !isBoolean(value) else { return nil }
        let d = value.doubleValue
        return d.isFinite ? d : nil
    }

    private static func point(_ json: [String: Any]?) -> Xyz { Xyz(number(json?["x"]), number(json?["y"]), number(json?["z"])) }

    /// The answer of the server, or nil when it is not an object with `machine_mm` (the answer is then said to be unreadable).
    public static func parse(_ body: String) -> CncPosition? {
        guard let data = body.data(using: .utf8), let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let machine = root["machine_mm"] as? [String: Any] else { return nil }
        let overrides = root["overrides"] as? [String: Any]
        var latched = false
        if let flag = root["latched"] as? NSNumber, isBoolean(flag) { latched = flag.boolValue }
        return CncPosition(machine: point(machine), work: point(root["work_mm"] as? [String: Any]), state: cleanPrinterText((root["state"] as? String) ?? ""),
                           spindleRpm: number(root["spindle_rpm"]), feedPct: number(overrides?["feed_pct"]), rapidPct: number(overrides?["rapid_pct"]),
                           spindlePct: number(overrides?["spindle_pct"]), latched: latched)
    }

    /// A coordinate with three decimals, or a dash when the machine did not say it.
    public static func mm(_ value: Double?) -> String {
        guard let value else { return "-" }
        return String(format: "%.3f", value)
    }

    /// A whole percentage or speed, or a dash (also when it is too big to be a whole number).
    public static func whole(_ value: Double?) -> String {
        guard let value, let rounded = Int64(exactly: value.rounded()) else { return "-" }
        return String(rounded)
    }
}
