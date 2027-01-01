// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Bambu.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// The few orders a machine of the plugin `bambu` takes (docs/MACHINE_PLUGINS.md of EH3D-SERVER): light, part fan, a temperature held for a time, pause and stop. A group exists only when the machine
/// names it in `detail.open_groups`; every order goes with `confirm: true` and the server decides in the end. What is missing is closed: no group, a ceiling of zero.
public struct BambuOrders: Equatable, Sendable {
    public var lightFan: Bool
    public var temperature: Bool
    public var printControl: Bool
    public var nozzleMaxC: Int
    public var bedMaxC: Int
    public var heatMaxS: Int
    public var any: Bool { lightFan || temperature || printControl }

    public init(lightFan: Bool = false, temperature: Bool = false, printControl: Bool = false, nozzleMaxC: Int = 0, bedMaxC: Int = 0, heatMaxS: Int = 0) {
        self.lightFan = lightFan; self.temperature = temperature; self.printControl = printControl
        self.nozzleMaxC = nozzleMaxC; self.bedMaxC = bedMaxC; self.heatMaxS = heatMaxS
    }

    public static func from(detail: [String: Any]?) -> BambuOrders {
        let open = Set((detail?["open_groups"] as? [Any])?.compactMap { $0 as? String } ?? [])
        let limits = detail?["limits"] as? [String: Any]
        func whole(_ key: String) -> Int { max(0, (limits?[key] as? NSNumber)?.intValue ?? 0) }
        return BambuOrders(lightFan: open.contains("light_fan"), temperature: open.contains("temperature"), printControl: open.contains("print_control"),
                           nozzleMaxC: whole("nozzle_max_c"), bedMaxC: whole("bed_max_c"), heatMaxS: whole("heat_max_s"))
    }

    /// A whole number from `min` to `max` as a person typed it, else nil.
    public static func wholeWithin(_ text: String, _ min: Int, _ max: Int) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= 6, trimmed.allSatisfy({ "0123456789".contains($0) }), let n = Int(trimmed), n >= min, n <= max else { return nil }
        return n
    }

    private static func body(_ fields: [String: Any]) -> String {
        var all = fields
        all["confirm"] = true
        let data = (try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    public static func lightBody(on: Bool) -> String { body(["mode": on ? "on" : "off"]) }
    public static func fanBody(percent: Int) -> String { body(["percent": percent]) }
    /// A target of 0 switches the heater off; the time is not sent then.
    public static func temperatureBody(heater: String, targetC: Int, seconds: Int) -> String {
        var fields: [String: Any] = ["heater": heater, "target_c": targetC]
        if targetC != 0 { fields["seconds"] = seconds }
        return body(fields)
    }
    public static func printBody(action: String) -> String { body(["action": action]) }
    /// The key under which an order is sent once: the stop of a print has its own, so a pause with no answer never holds it back.
    public static func gateKey(machine: String, order: String, body: String) -> String {
        "bambu \(machine) " + (order == "print" && body == printBody(action: "stop") ? "stop" : order)
    }
}

/// The certificate of a Bambu printer that the server remembers (switch `bambu_remember_certificate`): the machine says `detail.access.certificate_remembered: true` only when there is one to forget.
/// Forgetting it is `POST /work/machines/{id}/bambu/forget-certificate` with `confirm: true`, for an administrator; the next certificate the printer shows is then remembered instead.
public enum BambuCertificate {
    /// True only when the server says it keeps a certificate of this printer; anything else (no `access`, another kind, false, the number 1) is false.
    public static func remembered(detail: [String: Any]?) -> Bool {
        guard let access = detail?["access"] as? [String: Any], let flag = access["certificate_remembered"] as? NSNumber else { return false }
        return String(cString: flag.objCType) == "c" && flag.boolValue
    }

    public static func forgetBody() -> String {
        let data = (try? JSONSerialization.data(withJSONObject: ["confirm": true], options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// False only when the server answered that it had no certificate to forget (`forgotten: false`); an answer that is not understood counts as forgotten, the order was accepted.
    public static func wasForgotten(answer: String) -> Bool {
        guard let data = answer.data(using: .utf8), let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let flag = root["forgotten"] as? NSNumber, String(cString: flag.objCType) == "c" else { return true }
        return flag.boolValue
    }
}
