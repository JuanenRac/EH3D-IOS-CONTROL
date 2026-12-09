// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/LaserObjects.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the settings of single objects of a laser job (docs/MACHINE_PLUGINS.md and docs/CLIENT_SYNC.md of EH3D-SERVER; the contract of EH3D-PHOENIX-LASER, whose words, keys and codes these are):
// the objects of a vector job, the five changes a person may make to one of them (power, speed, passes, mode, layer), the rules that decide before anything is sent, and the reading of the answers of the
// two routes of the laser plugin. The rules here are a copy of the ones of the server so that a change that would be refused is shown before it is sent; the server decides in the end. The server only
// checks the changes for now: it applies nothing to a job and sends nothing to a machine. The pure part, so a test can check it without a screen. The same rules, in the same order, as the Android app
// (LaserObjects.kt) and EH3D-STUDIO (laserobjects.ts).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// One object of a vector job: its identity (the one the changes name), its name, its layer, how many strokes it has and how long it is.
public struct LaserObject: Equatable, Sendable {
    public let id: String
    public let name: String
    public let layer: String
    public let strokes: Int
    public let lengthMm: Double
    public init(id: String, name: String, layer: String, strokes: Int, lengthMm: Double) { self.id = id; self.name = name; self.layer = layer; self.strokes = strokes; self.lengthMm = lengthMm }
}

/// A layer of the job with the power and the speed its operation gives.
public struct ObjectLayer: Equatable, Sendable {
    public let layer: String
    public let powerPct: Double
    public let speed: Double
    public init(layer: String, powerPct: Double, speed: Double) { self.layer = layer; self.powerPct = powerPct; self.speed = speed }
}

/// The limits of the machine. `onExcess` holds the words `on_excess` takes on this machine: `reject`, and `clamp` only when the machine brings values back.
public struct ObjectLimits: Equatable, Sendable {
    public let maxPowerPct: Double
    public let maxSpeed: Double
    public let maxPasses: Int
    public let maxOverrides: Int
    public let onExcess: [String]
    public init(maxPowerPct: Double, maxSpeed: Double, maxPasses: Int, maxOverrides: Int, onExcess: [String]) {
        self.maxPowerPct = maxPowerPct; self.maxSpeed = maxSpeed; self.maxPasses = maxPasses; self.maxOverrides = maxOverrides; self.onExcess = onExcess
    }
}

/// The answer of `POST .../laser/objects`.
public struct ObjectList: Equatable, Sendable {
    public let count: Int
    public let digest: String
    public let objects: [LaserObject]
    public let layers: [ObjectLayer]
    public let limits: ObjectLimits
    public init(count: Int, digest: String, objects: [LaserObject], layers: [ObjectLayer], limits: ObjectLimits) { self.count = count; self.digest = digest; self.objects = objects; self.layers = layers; self.limits = limits }
}

/// One change as it is sent: the identity of the object and the keys that are given.
public struct Override: Equatable, Sendable {
    public let id: String
    public let power: Double?
    public let speed: Double?
    public let passes: Int?
    public let mode: String?
    public let layer: String?
    public init(id: String, power: Double? = nil, speed: Double? = nil, passes: Int? = nil, mode: String? = nil, layer: String? = nil) {
        self.id = id; self.power = power; self.speed = speed; self.passes = passes; self.mode = mode; self.layer = layer
    }
}

/// A rule that a change breaks: its code and the identity of the object it failed for.
public struct Refusal: Equatable, Sendable {
    public let code: String
    public let objectId: String
    public init(code: String, objectId: String) { self.code = code; self.objectId = objectId }
}

/// What a person typed for one object: an empty text leaves what the layer says.
public struct ObjectEdit: Equatable, Sendable {
    public var power: String
    public var speed: String
    public var passes: String
    public var mode: String
    public var layer: String
    public init(power: String = "", speed: String = "", passes: String = "", mode: String = "", layer: String = "") { self.power = power; self.speed = speed; self.passes = passes; self.mode = mode; self.layer = layer }

    /// True when nothing was typed for the object.
    public var blank: Bool { [power, speed, passes, mode, layer].allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
}

/// The vector job the changes are made for: its paths and its operations (what else a job holds stays out of the requests made here).
public struct Drawing: @unchecked Sendable {
    public let paths: [Any]
    public let operations: [Any]
    public init(paths: [Any], operations: [Any]) { self.paths = paths; self.operations = operations }
}

/// A note of the check of the server: the rule, the object and the sentence of the server.
public struct CheckedNote: Equatable, Sendable {
    public let code: String
    public let objectId: String
    public let message: String
    public init(code: String, objectId: String, message: String) { self.code = code; self.objectId = objectId; self.message = message }
}

/// The answer of `POST .../laser/objects/check`. `applied` and `forwarded` say whether the server applied the changes to a job and sent them to a machine: false for now. `digestMatches` is nil when no digest was sent.
public struct Checked: Equatable, Sendable {
    public let applied: Bool
    public let forwarded: Bool
    public let count: Int
    public let digestMatches: Bool?
    public let notes: [CheckedNote]
    public let overrides: [Override]
    public init(applied: Bool, forwarded: Bool, count: Int, digestMatches: Bool?, notes: [CheckedNote], overrides: [Override]) {
        self.applied = applied; self.forwarded = forwarded; self.count = count; self.digestMatches = digestMatches; self.notes = notes; self.overrides = overrides
    }
}

/// What the rules say about the changes typed for the objects of a list: the first rule that is broken (the one the server would tell), what would be brought back to a limit and the changes that were typed.
public struct ObjectsPreview: Equatable, Sendable {
    public let first: Refusal?
    public let notes: [Refusal]
    public let overrides: [Override]
    public init(first: Refusal?, notes: [Refusal], overrides: [Override]) { self.first = first; self.notes = notes; self.overrides = overrides }
}

/// The result of reading the job a person typed: the job, or why it is not one (`syntax` for text that is not JSON, `shape` for JSON that is not a job).
public struct DrawingParse: @unchecked Sendable {
    public let value: Drawing?
    public let reason: String
    public init(value: Drawing?, reason: String = "") { self.value = value; self.reason = reason }
}

/// The job the objects were listed for and the list the server gave; `token` tells one answer from another.
public struct LoadedObjects: @unchecked Sendable {
    public let drawing: Drawing
    public let list: ObjectList
    public let token: Int
    public init(drawing: Drawing, list: ObjectList, token: Int = 0) { self.drawing = drawing; self.list = list; self.token = token }
}

/// What the page of the objects of a laser job holds: the job as it was typed, what the server listed, what the person typed for each object, the choices, the answer of the check and the sentence of a problem.
public struct LaserObjectsState: @unchecked Sendable {
    public var machine: String
    public var drawingText: String
    public var loaded: LoadedObjects?
    public var edits: [String: ObjectEdit]
    public var excess: String
    public var maxText: String
    public var checked: Checked?
    public var problem: String
    public var busy: Bool
    public init(machine: String = "", drawingText: String = LaserObjects.exampleDrawing, loaded: LoadedObjects? = nil, edits: [String: ObjectEdit] = [:], excess: String = "reject", maxText: String = "",
                checked: Checked? = nil, problem: String = "", busy: Bool = false) {
        self.machine = machine; self.drawingText = drawingText; self.loaded = loaded; self.edits = edits; self.excess = excess; self.maxText = maxText; self.checked = checked; self.problem = problem; self.busy = busy
    }

    /// What the rules would say about the changes typed, before anything is sent; nil while no list is loaded.
    public var preview: ObjectsPreview? { loaded.map { LaserObjects.previewOf($0.list, edits, excess, maxText) } }

    /// True when the changes can go to the server to be checked: a list, at least one change and no rule broken.
    public var canCheck: Bool {
        guard !busy, let p = preview else { return false }
        return p.first == nil && !p.overrides.isEmpty
    }
}

public enum LaserObjects {
    /// The version of the section `objects` of the settings contract that the app understands.
    public static let schema = "eh3d.objects.contract/1"

    /// The most changes of a job: no client may raise it.
    public static let maxOverrides = 1000
    public static let codePrefix = "PHOENIX-LASER-OBJ-"

    public static let tooLarge = "PHOENIX-LASER-OBJ-TOO-LARGE"
    public static let syntax = "PHOENIX-LASER-OBJ-SYNTAX"
    public static let badId = "PHOENIX-LASER-OBJ-BAD-ID"
    public static let badKey = "PHOENIX-LASER-OBJ-BAD-KEY"
    public static let badValue = "PHOENIX-LASER-OBJ-BAD-VALUE"
    public static let duplicate = "PHOENIX-LASER-OBJ-DUPLICATE"
    public static let tooMany = "PHOENIX-LASER-OBJ-TOO-MANY"
    public static let empty = "PHOENIX-LASER-OBJ-EMPTY"
    public static let unknownId = "PHOENIX-LASER-OBJ-UNKNOWN-ID"
    public static let unknownLayer = "PHOENIX-LASER-OBJ-UNKNOWN-LAYER"
    public static let powerAboveLayer = "PHOENIX-LASER-OBJ-POWER-ABOVE-LAYER"
    public static let speedBelowLayer = "PHOENIX-LASER-OBJ-SPEED-BELOW-LAYER"
    public static let speedOverLimit = "PHOENIX-LASER-OBJ-SPEED-OVER-LIMIT"
    public static let passesOverLimit = "PHOENIX-LASER-OBJ-PASSES-OVER-LIMIT"
    public static let overLimit = "PHOENIX-LASER-OBJ-OVER-LIMIT"

    /// The stable codes of the contract of the objects, in the order of the contract. A refusal of the server starts its detail with one of them.
    public static let codes: [String] = [
        tooLarge, syntax, badId, badKey, badValue, duplicate, tooMany, empty, unknownId, unknownLayer,
        powerAboveLayer, speedBelowLayer, speedOverLimit, passesOverLimit, overLimit,
    ]

    /// The three modes an object may be given.
    public static let modes: [String] = ["cut", "engrave", "skip"]

    private static let speedMin = 1.0
    private static let speedMax = 30000.0
    private static let mostPasses = 1000.0
    private static let mostLayerChars = 64
    private static let eps = 1e-9

    /// A vector job to start from: two objects on the layer `cut` and one on `mark`.
    public static let exampleDrawing = """
    {
     "paths": [
      {"id": "logo", "name": "Logo", "layer": "cut", "points": [[10, 10], [30, 10], [30, 30]], "closed": true},
      {"id": "hole", "layer": "cut", "points": [[15, 15], [20, 15], [20, 20]], "closed": true},
      {"id": "label", "layer": "mark", "points": [[5, 5], [25, 5]]}
     ],
     "operations": [
      {"layer": "cut", "mode": "cut", "power_pct": 30, "speed": 600, "passes": 1},
      {"layer": "mark", "mode": "engrave", "power_pct": 10, "speed": 3000}
     ]
    }
    """

    /// The key of the text that says a code in the language of the person (`lo_code_power_above_layer`), or nil for a code of another family.
    public static func codeKey(_ code: String) -> String? {
        code.hasPrefix(codePrefix) && code.count > codePrefix.count ? "lo_code_" + String(code.dropFirst(codePrefix.count)).lowercased().replacingOccurrences(of: "-", with: "_") : nil
    }

    /// The refusal that a `422 bad_objects` of the server says: the code at the start of its detail and the first object it names between single quotes. Nil for any other error. `detail` is the detail
    /// of the error of the client.
    public static func refusalOf(code: String, detail: String) -> Refusal? {
        if code != "bad_objects" { return nil }
        guard let said = firstGroup(#"^(PHOENIX-LASER-OBJ-[A-Z-]+):"#, in: detail) else { return nil }
        return Refusal(code: said, objectId: firstGroup(#"'([^']*)'"#, in: detail) ?? "")
    }

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        guard let expression = try? NSRegularExpression(pattern: pattern), let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    // ---- reading JSON the way the Android app reads it (a boolean is not a number, a text is not a number)

    private static func object(_ text: String) -> [String: Any]? {
        guard let data = text.data(using: .utf8), let any = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return any as? [String: Any]
    }

    private static func isBool(_ any: Any?) -> Bool { (any as? NSNumber).map { String(cString: $0.objCType) == "c" } ?? false }

    private static func number(_ j: [String: Any], _ name: String) -> Double? {
        guard let n = j[name] as? NSNumber, !isBool(n) else { return nil }
        let d = n.doubleValue
        return d.isFinite ? d : nil
    }

    private static func text(_ j: [String: Any], _ name: String) -> String { (j[name] as? String) ?? "" }

    private static func bool(_ j: [String: Any], _ name: String) -> Bool? { isBool(j[name]) ? (j[name] as? NSNumber)?.boolValue : nil }

    /// A double as a whole number, brought to the range of an `Int` (a value outside it is never a trap).
    static func whole(_ d: Double) -> Int {
        if d >= 9.0e18 { return Int.max }
        if d <= -9.0e18 { return Int.min }
        return Int(d)
    }

    /// The answer of `POST .../laser/objects`, or nil when it is not a list of objects. An object with no id is not one; a missing name is its id.
    public static func parseList(_ body: String) -> ObjectList? {
        guard let root = object(body), let limits = root["limits"] as? [String: Any], let objects = root["objects"] as? [Any], let layers = root["layers"] as? [Any] else { return nil }
        var outObjects: [LaserObject] = []
        for item in objects {
            guard let o = item as? [String: Any] else { return nil }
            let id = text(o, "id")
            if id.isEmpty { return nil }
            let name = text(o, "name")
            outObjects.append(LaserObject(id: id, name: name.isEmpty ? id : name, layer: text(o, "layer"), strokes: number(o, "strokes").map(whole) ?? 1, lengthMm: number(o, "length_mm") ?? 0))
        }
        var outLayers: [ObjectLayer] = []
        for item in layers {
            guard let l = item as? [String: Any] else { return nil }
            guard let power = number(l, "power_pct"), let speed = number(l, "speed") else { return nil }
            if l["layer"] == nil { return nil }
            outLayers.append(ObjectLayer(layer: text(l, "layer"), powerPct: power, speed: speed))
        }
        guard let maxPower = number(limits, "max_power_pct"), let maxSpeed = number(limits, "max_speed"), let maxPasses = number(limits, "max_passes") else { return nil }
        let words = ((limits["on_excess"] as? [Any]) ?? []).compactMap { $0 as? String }
        // `reject` is always there; `clamp` only when the machine says so
        let onExcess = words.contains("reject") ? words : ["reject"] + words.filter { $0 != "clamp" }
        let most = min(max(number(limits, "max_overrides").map(whole) ?? maxOverrides, 1), maxOverrides)
        return ObjectList(count: outObjects.count, digest: text(root, "digest"), objects: outObjects, layers: outLayers,
                          limits: ObjectLimits(maxPowerPct: maxPower, maxSpeed: maxSpeed, maxPasses: whole(maxPasses), maxOverrides: most, onExcess: onExcess))
    }

    /// The answer of `POST .../laser/objects/check`, or nil when it is not one (`ok` is not true).
    public static func parseChecked(_ body: String) -> Checked? {
        guard let root = object(body), bool(root, "ok") == true else { return nil }
        var notes: [CheckedNote] = []
        for item in (root["notes"] as? [Any]) ?? [] {
            guard let n = item as? [String: Any] else { continue }
            let code = text(n, "code")
            if !code.isEmpty { notes.append(CheckedNote(code: code, objectId: text(n, "object"), message: text(n, "message"))) }
        }
        var overrides: [Override] = []
        for item in (root["overrides"] as? [Any]) ?? [] {
            guard let o = item as? [String: Any] else { continue }
            let id = text(o, "id")
            if id.isEmpty { continue }
            overrides.append(Override(id: id, power: number(o, "power"), speed: number(o, "speed"), passes: number(o, "passes").map(whole), mode: o["mode"] as? String, layer: o["layer"] as? String))
        }
        return Checked(applied: bool(root, "applied") ?? false, forwarded: bool(root, "forwarded") ?? false, count: number(root, "count").map(whole) ?? overrides.count,
                       digestMatches: bool(root, "digest_matches"), notes: notes, overrides: overrides)
    }

    /// The job a person typed: a JSON object with a list of paths (not empty) and a list of operations.
    public static func parseDrawing(_ body: String) -> DrawingParse {
        guard let root = object(body) else { return DrawingParse(value: nil, reason: "syntax") }
        guard let paths = root["paths"] as? [Any], !paths.isEmpty, let operations = root["operations"] as? [Any] else { return DrawingParse(value: nil, reason: "shape") }
        return DrawingParse(value: Drawing(paths: paths, operations: operations))
    }

    /// A JSON object as text, with its keys in order (the same request is always the same text).
    private static func render(_ value: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    /// The body of the route that lists the objects: the job.
    public static func listBody(_ drawing: Drawing) -> String { render(["paths": drawing.paths, "operations": drawing.operations]) }

    /// A number as a person types it (a comma is a point); nil when it is empty or is not a plain number (no sign, no exponent, no suffix).
    public static func typed(_ input: String) -> Double? {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let parts = t.split(separator: ".", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        if parts.count > 2 { return nil }
        let digits = { (s: String) -> Bool in s.unicodeScalars.allSatisfy { $0.value >= 48 && $0.value <= 57 } }
        guard parts.allSatisfy(digits) else { return nil }
        // `12`, `12.5` and `.5` are numbers; `12.`, `.` and nothing are not
        if parts.count == 1 { if parts[0].isEmpty { return nil } } else if parts[1].isEmpty { return nil }
        guard let value = Double(t), value.isFinite else { return nil }
        return value
    }

    /// The change a person typed for an object: the override, nothing (nil) when nothing was typed, or a refusal with `PHOENIX-LASER-OBJ-BAD-VALUE` for a value that is not a number in its range, a mode
    /// or a layer name the server would take.
    public static func toOverride(_ id: String, _ e: ObjectEdit) -> (override: Override?, refusal: Refusal?) {
        let bad: (override: Override?, refusal: Refusal?) = (nil, Refusal(code: badValue, objectId: id))
        if e.blank { return (nil, nil) }
        func given(_ s: String) -> Bool { !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        var power: Double?
        var speed: Double?
        var passes: Int?
        var mode: String?
        var layer: String?
        if given(e.power) {
            guard let n = typed(e.power), n > 0.0 && n <= 100.0 else { return bad }
            power = n
        }
        if given(e.speed) {
            guard let n = typed(e.speed), n >= speedMin && n <= speedMax else { return bad }
            speed = n
        }
        if given(e.passes) {
            guard let n = typed(e.passes), n == n.rounded(.down), n >= 1.0, n <= mostPasses else { return bad }
            passes = Int(n)
        }
        if given(e.mode) {
            let m = e.mode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !modes.contains(m) { return bad }
            mode = m
        }
        if given(e.layer) {
            let l = e.layer.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            // no control character and no comma, as the server says
            if l.utf16.count > mostLayerChars || l.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7f || $0 == "," }) { return bad }
            layer = l
        }
        return (Override(id: id, power: power, speed: speed, passes: passes, mode: mode, layer: layer), nil)
    }

    /// The most changes a request may hold: what the machine says, never over 1000, and what the person typed when it is lower (a client only lowers the limit).
    public static func hardenedMax(_ limit: Int, _ typedText: String) -> Int {
        let ceiling = min(max(limit, 1), maxOverrides)
        guard let n = typed(typedText) else { return ceiling }
        return whole(min(Double(ceiling), max(1.0, n.rounded(.down))))
    }

    /// The `on_excess` the app sends: `clamp` only when the person chose it and the machine takes it, `reject` otherwise.
    public static func allowedExcess(_ limits: ObjectLimits, _ chosen: String) -> String { chosen == "clamp" && limits.onExcess.contains("clamp") ? "clamp" : "reject" }

    /// What the rules of the server would say about the changes typed for the objects of a list, before anything is sent: the same rules in the same order (a value that does not read, too many changes,
    /// an object or a layer that is not there, then power over the layer or the machine, speed over the machine or under the layer, passes over the machine). With `clamp` an excess is a note and the
    /// value is brought back; what no value can bring back is still a refusal. `maxOverrides` may only be lower than what the machine allows.
    public static func previewRules(_ list: ObjectList, _ edits: [String: ObjectEdit], _ onExcess: String, _ maxChanges: Int = LaserObjects.maxOverrides) -> ObjectsPreview {
        var overrides: [Override] = []
        var notes: [Refusal] = []
        let most = hardenedMax(min(list.limits.maxOverrides, maxChanges), "")
        for o in list.objects {
            let (value, refusal) = toOverride(o.id, edits[o.id] ?? ObjectEdit())
            if let refusal { return ObjectsPreview(first: refusal, notes: notes, overrides: overrides) }
            guard let value else { continue }
            if overrides.count >= most { return ObjectsPreview(first: Refusal(code: tooMany, objectId: o.id), notes: notes, overrides: overrides) }
            overrides.append(value)
        }
        var layers: [String: ObjectLayer] = [:]
        for l in list.layers { layers[l.layer.lowercased()] = l }
        var byId: [String: LaserObject] = [:]
        for o in list.objects { byId[o.id] = o }
        for ov in overrides {
            if let layer = ov.layer, layers[layer] == nil { return ObjectsPreview(first: Refusal(code: unknownLayer, objectId: ov.id), notes: notes, overrides: overrides) }
        }
        let lim = list.limits
        for ov in overrides {
            guard let obj = byId[ov.id] else { return ObjectsPreview(first: Refusal(code: unknownId, objectId: ov.id), notes: notes, overrides: overrides) }
            let base = layers[ov.layer ?? obj.layer.lowercased()]
            func refuse(_ code: String) -> ObjectsPreview { ObjectsPreview(first: Refusal(code: code, objectId: ov.id), notes: notes, overrides: overrides) }
            var power = ov.power
            var speed = ov.speed
            var passes = ov.passes
            if let p = power {
                guard let base else { return refuse(unknownLayer) }
                let ceiling = min(base.powerPct, lim.maxPowerPct)
                if p > ceiling + eps {
                    if onExcess == "reject" { return refuse(powerAboveLayer) }
                    notes.append(Refusal(code: powerAboveLayer, objectId: ov.id))
                    power = ceiling
                }
            }
            if let s = speed {
                guard let base else { return refuse(unknownLayer) }
                if s > lim.maxSpeed + eps {
                    if onExcess == "reject" { return refuse(speedOverLimit) }
                    notes.append(Refusal(code: speedOverLimit, objectId: ov.id))
                    speed = lim.maxSpeed
                } else if s < base.speed - eps {
                    if onExcess == "reject" { return refuse(speedBelowLayer) }
                    notes.append(Refusal(code: speedBelowLayer, objectId: ov.id))
                    speed = base.speed
                }
            }
            if let n = passes, n > lim.maxPasses {
                if onExcess == "reject" { return refuse(passesOverLimit) }
                notes.append(Refusal(code: passesOverLimit, objectId: ov.id))
                passes = lim.maxPasses
            }
            let over = (power.map { $0 > lim.maxPowerPct + eps } ?? false) || (speed.map { $0 > lim.maxSpeed + eps } ?? false) || (passes.map { $0 > lim.maxPasses } ?? false)
            if over && ov.mode != "skip" { return refuse(overLimit) }
        }
        return ObjectsPreview(first: nil, notes: notes, overrides: overrides)
    }

    /// The preview of what is on the page: the `on_excess` the machine allows and the most changes lowered by what the person typed.
    public static func previewOf(_ list: ObjectList, _ edits: [String: ObjectEdit], _ chosenExcess: String, _ maxText: String) -> ObjectsPreview {
        previewRules(list, edits, allowedExcess(list.limits, chosenExcess), hardenedMax(list.limits.maxOverrides, maxText))
    }

    /// One change as the request writes it: the identity and only the keys that are given.
    public static func overrideJson(_ o: Override) -> [String: Any] {
        var j: [String: Any] = ["id": o.id]
        if let v = o.power { j["power"] = v }
        if let v = o.speed { j["speed"] = v }
        if let v = o.passes { j["passes"] = v }
        if let v = o.mode { j["mode"] = v }
        if let v = o.layer { j["layer"] = v }
        return j
    }

    /// The request the check route takes: the job, the changes, `on_excess` (only when it is `clamp`), the most changes (only when lowered) and the digest of the list they were made for. The keys are in order.
    public static func checkBody(_ drawing: Drawing, _ list: ObjectList, _ preview: ObjectsPreview, _ onExcess: String, _ typedMax: String) -> String {
        var body: [String: Any] = ["paths": drawing.paths, "operations": drawing.operations, "overrides": preview.overrides.map { overrideJson($0) }, "digest": list.digest]
        if onExcess == "clamp" { body["on_excess"] = "clamp" }
        let most = hardenedMax(list.limits.maxOverrides, typedMax)
        if most < list.limits.maxOverrides { body["max_overrides"] = most }
        return render(body)
    }

    /// A number as the texts write it: a whole number without a decimal point.
    public static func plain(_ n: Double) -> String { n == n.rounded(.down) && abs(n) < 1e15 ? String(Int64(n)) : String(describing: n) }
}

/// The texts of the page of the objects in the eight languages (`Resources/laser-objects-texts.json`): `{"lo_key": {"en": "...", "es": "...", ...}}`, the rows `lo_*` of Studio. A language the table does not
/// have shows English; the same table as the Android app, byte for byte.
public enum LaserObjectsTexts {
    private final class Store: @unchecked Sendable {
        private let lock = NSLock()
        private var rows: [String: [String: String]] = [:]
        func get() -> [String: [String: String]] { lock.lock(); defer { lock.unlock() }; return rows }
        func set(_ value: [String: [String: String]]) { lock.lock(); defer { lock.unlock() }; rows = value }
    }

    private static let store = Store()

    /// True once a table has been installed.
    public static var loaded: Bool { !store.get().isEmpty }

    /// The table of a JSON text `{"key": {"language": "text"}}`; an entry that is not an object is left out; a text that is not an object throws.
    public static func parse(_ json: String) throws -> [String: [String: String]] {
        guard let data = json.data(using: .utf8), let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ApiError(status: 0, code: "bad_json", detail: "not a JSON object") }
        var out: [String: [String: String]] = [:]
        for (key, value) in root {
            guard let row = value as? [String: Any] else { continue }
            out[key] = row.compactMapValues { $0 as? String }
        }
        return out
    }

    /// Puts a table in place (the tests do it without a bundle); a text that is not a table throws and leaves the one that was there.
    public static func install(_ json: String) throws { store.set(try parse(json)) }

    /// Loads the table once with `read`; a table that cannot be read leaves the page with the key as its text.
    public static func ensureLoaded(_ read: () throws -> String) {
        if loaded { return }
        if let text = try? read() { try? install(text) }
    }

    /// The table shipped inside the package.
    public static func bundledText() throws -> String {
        guard let url = Bundle.module.url(forResource: "laser-objects-texts", withExtension: "json") else { throw ApiError(status: 0, code: "missing_table", detail: "laser-objects-texts.json") }
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Loads the table of the package once.
    public static func ensureBundled() { ensureLoaded(bundledText) }

    public static func keys() -> Set<String> { Set(store.get().keys) }

    /// The text of `key` in `language`, with `{name}` holes filled from `vars`; the key itself when the table does not have it.
    public static func text(_ key: String, language: String, vars: [String: Any] = [:]) -> String {
        var out = store.get()[key].map { contractText($0, language) } ?? ""
        if out.isEmpty { out = key }
        for (name, value) in vars { out = out.replacingOccurrences(of: "{\(name)}", with: String(describing: value)) }
        return out
    }

    /// The sentence of a rule of the contract of the objects in `language`; the code itself when this table does not know it.
    public static func codeText(_ code: String, language: String) -> String {
        guard let key = LaserObjects.codeKey(code) else { return code }
        return store.get()[key] != nil ? text(key, language: language) : code
    }
}
