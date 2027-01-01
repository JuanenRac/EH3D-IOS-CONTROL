// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Prepare.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - preparing a job from the phone: what to do (drilling, routing, both or a free G-code program), the tools of the file with their count, the ones switched off, the tool to start at
// and the requests the server takes (docs/API.md of EH3D-SERVER). The same rules as the Android app, so both behave the same; the pure part, so a test can check it without a screen.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// What the job does: drilling, routing, both (two jobs, one after the other) or a free G-code program.
public enum Work: CaseIterable, Sendable { case drill, route, both, gcode }

/// The two kinds of work that come from files.
public enum Side: Sendable {
    case drill, route
    public var kind: String { self == .drill ? "drill" : "route" }
}

/// What the phone knows of the file of one side: its name and text, the text of the tool table (optional), and what the server planned from them.
public struct SideState: Equatable, Sendable {
    public var fileName = "", text = "", tableName = "", tableText = ""
    public var view: JobView?
    public var off: Set<Int> = []
    public var startAt: Int?
    public var error = ""
    /// The plan of the job without the tools that are left out; `view` stays whole for the list of tools.
    public var trimmed: JobView?
    public init(fileName: String = "", text: String = "", tableName: String = "", tableText: String = "", view: JobView? = nil, off: Set<Int> = [], startAt: Int? = nil, error: String = "") {
        self.fileName = fileName; self.text = text; self.tableName = tableName; self.tableText = tableText; self.view = view; self.off = off; self.startAt = startAt; self.error = error
    }
    public var hasFile: Bool { !text.isEmpty }
}

public enum Prepare {
    /// The biggest file the phone sends (the server has its own limit and refuses a bigger one with `too_big`).
    public static let maxFileBytes = 8 * 1024 * 1024

    /// What each work needs of a machine: the connection `node` takes drilling and routing, `grbl` G-code only and `demo` all of them.
    public static func machineTakes(_ connection: String, _ work: Work) -> Bool {
        switch connection {
        case "grbl": return work == .gcode
        case "node": return work != .gcode
        default: return true
        }
    }

    /// The works a machine can be given, in the order of the picker.
    public static func works(_ connection: String) -> [Work] { Work.allCases.filter { machineTakes(connection, $0) } }

    /// The tools of a file in the order the job does them: the one the work uses first comes first.
    public static func toolOrder(_ view: JobView) -> [Int] {
        var order: [Int] = []
        for h in view.holes where !order.contains(h.tool) { order.append(h.tool) }
        for p in view.paths where !order.contains(p.pen) { order.append(p.pen) }
        if order.isEmpty { for t in view.tools where !order.contains(t.number) { order.append(t.number) } }
        return order
    }

    /// The tools to leave out: the ones switched off and, when the job starts at a tool, every one that comes before it in the order of the job.
    public static func skipTools(order: [Int], off: Set<Int>, startAt: Int?) -> [Int] {
        var out = off
        if let first = startAt, order.contains(first) { for t in order { if t == first { break }; out.insert(t) } }
        return order.filter { out.contains($0) } + off.filter { !order.contains($0) }.sorted()
    }

    /// True when every tool of the file is left out (the server would refuse the job with `no_work`).
    public static func nothingLeft(order: [Int], skipped: [Int]) -> Bool { !order.isEmpty && order.allSatisfy { skipped.contains($0) } }

    /// The plan of what is going to be sent: the whole one, or the one without the tools left out, which is nil until the server has answered.
    public static func summaryView(_ st: SideState) -> JobView? {
        guard let view = st.view else { return nil }
        return skipTools(order: toolOrder(view), off: st.off, startAt: st.startAt).isEmpty ? view : st.trimmed
    }

    /// Starting at a tool: choosing the one already chosen takes the choice back, and a tool that is switched off cannot be the start.
    public static func toggleStartAt(current: Int?, tool: Int, off: Set<Int>) -> Int? { off.contains(tool) ? current : (current == tool ? nil : tool) }

    /// Switching a tool off (or on again).
    public static func toggleOff(_ off: Set<Int>, tool: Int) -> Set<Int> { var o = off; if o.contains(tool) { o.remove(tool) } else { o.insert(tool) }; return o }

    private static func header(_ ncd: String, has pattern: String) -> Bool {
        String(ncd.prefix(20_000)).range(of: pattern, options: .regularExpression) != nil
    }
    private static let inchHeader = #"(?m)^\s*(INCH\b|M72\s*$)"#

    /// Whether the header of an Excellon file says in what unit it is written.
    public static func drillUnitKnown(_ ncd: String) -> Bool { header(ncd, has: inchHeader) || header(ncd, has: #"(?m)^\s*(METRIC\b|M71\s*$)"#) }

    /// The diameters an Excellon file declares in its header (`T01C0.80`), by tool number, in millimetres when it says that it is in inches; as written when it says no unit; empty when it declares none.
    public static func declaredDiameters(_ ncd: String) -> [Int: Double] {
        guard let re = try? NSRegularExpression(pattern: #"^\s*T(\d+)\s*C(\d*\.?\d+)"#, options: [.anchorsMatchLines]) else { return [:] }
        let head = String(ncd.prefix(20_000))
        let ns = head as NSString
        let scale = header(ncd, has: inchHeader) ? 25.4 : 1.0
        var out: [Int: Double] = [:]
        for m in re.matches(in: head, range: NSRange(location: 0, length: ns.length)) {
            // a tool number beyond 32 bits is a damaged file, as on the Android app (whose Int has 32 bits)
            guard let n = Int(ns.substring(with: m.range(at: 1))), n <= Int(Int32.max), let d = Double(ns.substring(with: m.range(at: 2))) else { continue }
            if out[n] == nil { out[n] = d * scale }
        }
        return out
    }

    private static func encode(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]), let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }

    /// The request that plans a drilling or routing job from the text of the files.
    public static func fileBody(side: Side, name: String, text: String, tableText: String, skipTools: [Int], drillFormat: String = "") -> String {
        var files: [String: Any] = [:]
        if side == .drill { files["ncd"] = text; if !tableText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { files["dtd"] = tableText } }
        else { files["plt"] = text; if !tableText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { files["rtd"] = tableText } }
        var body: [String: Any] = ["kind": side.kind, "files": files]
        // the format of a drilling file that does not declare one goes only when a person chose it
        if side == .drill && drillFormats.contains(drillFormat) { body["drill_format"] = drillFormat }
        if !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { body["name"] = name }
        if !skipTools.isEmpty { body["skip_tools"] = skipTools }
        return encode(body)
    }

    /// The number formats the server takes for a drilling file that does not declare one. None is chosen unless a person chooses it.
    public static let drillFormats = ["mils", "inch-2.4-tz", "inch-2.4-lz", "metric-3.3-tz", "metric-3.3-lz"]

    /// True when the server refused a drilling file because it does not declare how its numbers are written (or the chosen format does not fit it).
    public static func needsDrillFormat(code: String, detail: String) -> Bool { code == "bad_ncd" && detail.contains("EH3D-FORMATS-014") }

    /// The request that plans a free G-code program: `skip` lines already done; `restoreOutputs` (off by default) turns the coolant on again. The spindle does not depend on it: the server starts the one the program had on, after the operator confirms.
    public static func gcodeBody(name: String, gcode: String, skip: Int, restoreOutputs: Bool) -> String {
        var body: [String: Any] = ["kind": "gcode", "gcode": gcode, "skip": max(skip, 0), "restore_outputs": restoreOutputs]
        if !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { body["name"] = name }
        return encode(body)
    }

    /// True while a side still holds the files a plan was asked for: a plan that comes back after another file was chosen is thrown away.
    public static func samePlanInput(_ asked: SideState, _ now: SideState) -> Bool { asked.text == now.text && asked.tableText == now.tableText }

    /// The name of the job: the file without its extension.
    public static func jobName(_ fileName: String) -> String {
        let base = (fileName as NSString).deletingPathExtension
        return String((base.isEmpty ? fileName : base).prefix(60))
    }

    /// The number of lines of a program (counting blank and comment lines, as `skip` does).
    /// Counted by scalars: Swift reads a carriage return and a line feed together as one character, so counting characters would take a file of Windows line ends for a single line.
    public static func lineCount(_ text: String) -> Int {
        if text.isEmpty { return 0 }
        let feeds = text.unicodeScalars.reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
        return feeds + (text.unicodeScalars.last == "\n" ? 0 : 1)
    }

    /// The start line once a file is picked: kept when there was no program yet (a resume that asks for its file), back to the first line when another program replaces one.
    public static func lineAfterPick(before: String, line: Int) -> Int { before.isEmpty ? line : 0 }

    /// The `skip` to go on with after a stop: the line the job says, never beyond the program.
    public static func resumeSkip(line: Int, total: Int) -> Int { min(max(line, 0), max(total, 0)) }
}
