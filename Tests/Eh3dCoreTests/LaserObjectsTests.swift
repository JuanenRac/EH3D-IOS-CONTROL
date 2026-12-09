// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/LaserObjectsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// A server of the test with the two routes of the laser plugin for the objects of a job. It writes down every request. Tests of this file run one at a time.
private final class ObjectsSim: URLProtocol {
    struct Seen {
        let method: String
        let path: String
        let authorization: String
        let body: String
    }

    static let lock = NSLock()
    static var seen: [Seen] = []
    static var reply: (Seen) -> (Int, String) = { _ in (404, "{}") }

    static func reset(_ reply: @escaping (Seen) -> (Int, String)) {
        lock.lock(); defer { lock.unlock() }
        seen = []
        self.reply = reply
    }

    static var asked: [Seen] { lock.lock(); defer { lock.unlock() }; return seen }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ObjectsSim.self]
        return URLSession(configuration: configuration)
    }

    private static func body(of request: URLRequest) -> String {
        if let data = request.httpBody { return String(decoding: data, as: UTF8.self) }
        guard let stream = request.httpBodyStream else { return "" }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func answer(_ item: Seen) -> (Int, String) {
        lock.lock(); defer { lock.unlock() }
        seen.append(item)
        return reply(item)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        let item = Seen(method: request.httpMethod ?? "GET", path: url.path, authorization: request.value(forHTTPHeaderField: "Authorization") ?? "", body: ObjectsSim.body(of: request))
        let (status, text) = ObjectsSim.answer(item)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// The settings of single objects of a laser job: the section `objects` of the settings contract (the copy of the app), the texts in eight languages, the reading of the two answers of the server, the rules
/// that decide before anything is sent (the same as the server, Studio and the Android app), the limits that can only be hardened, the request of the check and the client against a simulated server.
/// All the data is made up; nothing was tried on a laser. The same cases as the Android app (LaserObjectsTest).
final class LaserObjectsTests: XCTestCase {
    private let languages = ["en", "es", "it", "de", "fr", "pt", "zh", "ja"]
    private let digest = String(repeating: "a", count: 64)
    private let here = URL(fileURLWithPath: #filePath)
    private var resources: URL { here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/Eh3dCore/Resources") }

    /// The list of the made-up drawing of the tests of the server: two objects on the layer `cut` (30 % at 600) and one on `mark` (10 % at 3000) on a machine of at most 40 %, 6000 mm/min and 100 passes.
    private func listText(_ onExcess: String = #"["reject"]"#, most: Int = 1000) -> String {
        """
        {"count":3,"digest":"\(digest)",
         "objects":[{"id":"logo","name":"Logo","layer":"cut","strokes":1,"length_mm":68.284},{"id":"s2","name":"s2","layer":"mark","strokes":1,"length_mm":1.0},{"id":"logo~2","name":"logo~2","layer":"cut","strokes":2,"length_mm":10}],
         "layers":[{"layer":"cut","power_pct":30,"speed":600},{"layer":"mark","power_pct":10,"speed":3000}],
         "limits":{"max_power_pct":40,"max_speed":6000,"max_passes":100,"max_overrides":\(most),"on_excess":\(onExcess)}}
        """
    }

    private func list(_ onExcess: String = #"["reject"]"#, most: Int = 1000) throws -> ObjectList { try XCTUnwrap(LaserObjects.parseList(listText(onExcess, most: most))) }

    private func edits(_ pairs: (String, ObjectEdit)...) -> [String: ObjectEdit] { Dictionary(pairs, uniquingKeysWith: { _, last in last }) }

    private func dict(_ text: String) throws -> [String: Any] { try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]) }

    private func drawing() throws -> Drawing { try XCTUnwrap(LaserObjects.parseDrawing(LaserObjects.exampleDrawing).value) }

    override func setUpWithError() throws {
        try super.setUpWithError()
        try LaserObjectsTexts.install(String(contentsOf: resources.appendingPathComponent("laser-objects-texts.json"), encoding: .utf8))
    }

    // ---- the section of the contract

    private func section() throws -> [String: Any] {
        let root = try dict(try String(contentsOf: resources.appendingPathComponent("settings-contract.json"), encoding: .utf8))
        return try XCTUnwrap(root["objects"] as? [String: Any])
    }

    private func entries() throws -> [[String: Any]] {
        let s = try section()
        return ((s["keys"] as? [[String: Any]]) ?? []) + ((s["set"] as? [[String: Any]]) ?? [])
    }

    func testTheCopyOfTheContractHasTheSectionOfTheObjects() throws {
        let s = try section()
        XCTAssertEqual(s["schema"] as? String, LaserObjects.schema)
        XCTAssertEqual(s["plugin"] as? String, "laser")
        XCTAssertEqual(try entries().compactMap { $0["key"] as? String }, ["power", "speed", "passes", "mode", "layer", "on_excess", "max_overrides"])
    }

    func testTheCodesOfTheAppAreTheCodesOfTheContract() throws {
        let s = try section()
        let codes = (s["codes"] as? [String]) ?? []
        XCTAssertEqual(codes, LaserObjects.codes)
        XCTAssertEqual(codes.count, 15)
        let when = try XCTUnwrap(s["codes_when"] as? [String: String])
        for code in codes { XCTAssertFalse((when[code] ?? "").isEmpty, code) }
    }

    func testEveryKeyHasItsLabelAndItsHelpInEightLanguages() throws {
        for e in try entries() {
            for what in ["label", "help"] {
                let texts = try XCTUnwrap(e[what] as? [String: String], "\(e["key"] ?? "") \(what)")
                for lang in ["en", "es", "de", "fr", "it", "ja", "zh", "pt"] { XCTAssertFalse((texts[lang] ?? "").isEmpty, "\(e["key"] ?? "") \(what) \(lang)") }
            }
        }
    }

    func testThePowerCanOnlyBeLoweredAndTheSpeedOnlyRaised() throws {
        var by: [String: [String: Any]] = [:]
        for e in try entries() { by[e["key"] as? String ?? ""] = e }
        func write(_ key: String) throws -> [String: Any] { try XCTUnwrap(by[key]?["write"] as? [String: Any]) }
        XCTAssertEqual(try write("power")["mode"] as? String, "tighten_only")
        XCTAssertEqual(try write("power")["stricter"] as? String, "lower")
        XCTAssertEqual(try write("speed")["mode"] as? String, "tighten_only")
        XCTAssertEqual(try write("speed")["stricter"] as? String, "higher")
        XCTAssertEqual(try write("mode")["mode"] as? String, "any")
        XCTAssertEqual(by["max_overrides"]?["max"] as? Int, LaserObjects.maxOverrides)
        XCTAssertEqual(by["on_excess"]?["default"] as? String, "reject")
        XCTAssertEqual(try write("on_excess")["stricter"] as? String, "reject")
    }

    // ---- the texts

    func testTheTextsAreTheRowsOfStudioInEightLanguagesWithTheSameHoles() throws {
        let keys = LaserObjectsTexts.keys()
        XCTAssertEqual(keys.count, 53)
        let hole = try NSRegularExpression(pattern: #"\{[a-z]+\}"#)
        func holes(_ s: String) -> [String] { hole.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } }.sorted() }
        for key in keys {
            let english = LaserObjectsTexts.text(key, language: "en")
            for lang in languages {
                let text = LaserObjectsTexts.text(key, language: lang)
                XCTAssertTrue(!text.trimmingCharacters(in: .whitespaces).isEmpty && text != key, "\(key) \(lang)")
                XCTAssertEqual(holes(english), holes(text), "\(key) \(lang)")
            }
        }
        // only English is allowed to read like English (a table that is only English is not translated)
        XCTAssertEqual(LaserObjectsTexts.text("lo_title", language: "es"), "Ajustes por objeto")
        XCTAssertEqual(LaserObjectsTexts.text("lo_title", language: "pt-PT"), "Defini\u{00e7}\u{00f5}es por objeto")
    }

    func testEveryRuleOfTheContractHasItsSentenceInEveryLanguage() {
        for code in LaserObjects.codes {
            let key = LaserObjects.codeKey(code)
            XCTAssertNotNil(key, code)
            XCTAssertTrue(LaserObjectsTexts.keys().contains(key ?? ""), code)
            for lang in languages { XCTAssertNotEqual(LaserObjectsTexts.codeText(code, language: lang), code, "\(code) \(lang)") }
        }
        XCTAssertEqual(LaserObjectsTexts.codeText("NOT-MINE", language: "es"), "NOT-MINE", "a code of another family is shown as it is")
        XCTAssertEqual(LaserObjectsTexts.codeText(LaserObjects.codePrefix + "NEW", language: "es"), LaserObjects.codePrefix + "NEW", "a code a newer server adds is shown as it is")
        XCTAssertNil(LaserObjects.codeKey("other"))
        XCTAssertNil(LaserObjects.codeKey(LaserObjects.codePrefix))
        XCTAssertEqual(LaserObjects.codeKey(LaserObjects.powerAboveLayer), "lo_code_power_above_layer")
    }

    func testATextFillsItsHolesAndAnUnknownKeyIsShownAsItIs() {
        XCTAssertEqual(LaserObjectsTexts.text("lo_accepted", language: "en", vars: ["n": 3]), "The server accepts these changes (3).")
        XCTAssertEqual(LaserObjectsTexts.text("lo_nothing", language: "en"), "lo_nothing")
        XCTAssertEqual(LaserObjectsTexts.text("lo_title", language: "xx"), LaserObjectsTexts.text("lo_title", language: "en"), "a language the table does not have shows English")
    }

    func testTheTableOfThePackageIsTheFileOfTheAppAndATextThatIsNotATableThrows() throws {
        let file = try String(contentsOf: resources.appendingPathComponent("laser-objects-texts.json"), encoding: .utf8)
        XCTAssertEqual(try LaserObjectsTexts.bundledText(), file)
        LaserObjectsTexts.ensureBundled()
        XCTAssertTrue(LaserObjectsTexts.loaded)
        XCTAssertThrowsError(try LaserObjectsTexts.install("not json"))
        XCTAssertThrowsError(try LaserObjectsTexts.install("[]"))
        XCTAssertEqual(LaserObjectsTexts.keys().count, 53, "a table that is not one leaves the one that was there")
        XCTAssertEqual(try LaserObjectsTexts.parse(#"{"a":{"en":"x","n":3},"b":"no"}"#), ["a": ["en": "x"]])
        LaserObjectsTexts.ensureLoaded { throw ApiError(status: 0, code: "x", detail: "x") }
        XCTAssertTrue(LaserObjectsTexts.loaded)
    }

    // ---- what the server says

    func testTheListOfTheObjectsIsRead() throws {
        let l = try list()
        XCTAssertEqual(l.count, 3)
        XCTAssertEqual(l.digest, digest)
        XCTAssertEqual(l.objects.map { $0.id }, ["logo", "s2", "logo~2"])
        XCTAssertEqual(l.objects[0].name, "Logo")
        XCTAssertEqual(l.objects[0].lengthMm, 68.284, accuracy: 1e-9)
        XCTAssertEqual(l.objects[2].strokes, 2)
        XCTAssertEqual(l.layers.map { $0.layer }, ["cut", "mark"])
        XCTAssertEqual(l.limits.maxPowerPct, 40)
        XCTAssertEqual(l.limits.maxSpeed, 6000)
        XCTAssertEqual(l.limits.maxPasses, 100)
        XCTAssertEqual(l.limits.onExcess, ["reject"])
    }

    func testAListThatIsNotOneIsRefusedAndNeverBecomesAnEmptyList() {
        XCTAssertNil(LaserObjects.parseList("not json"))
        XCTAssertNil(LaserObjects.parseList("{}"))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[{"name":"no id"}],"layers":[],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[],"layers":[{"layer":"a"}],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[],"layers":[],"limits":{"max_power_pct":"1","max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[1],"layers":[],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[],"layers":[3],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[],"layers":[{"power_pct":1,"speed":1}],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#))
        XCTAssertNil(LaserObjects.parseList(#"{"objects":[],"layers":[],"limits":{"max_power_pct":true,"max_speed":1,"max_passes":1}}"#), "a boolean is not a number")
        XCTAssertEqual(LaserObjects.parseList(#"{"objects":[],"layers":[],"limits":{"max_power_pct":1,"max_speed":1,"max_passes":1}}"#)?.count, 0, "a job with no objects is a list with none")
    }

    func testTheMostChangesAreNeverOverThousandAndRejectIsAlwaysThere() throws {
        XCTAssertEqual(try list(most: 5000).limits.maxOverrides, 1000)
        XCTAssertEqual(try list(most: 7).limits.maxOverrides, 7)
        XCTAssertEqual(try list(most: 0).limits.maxOverrides, 1)
        XCTAssertEqual(try list(#"["reject","clamp"]"#).limits.onExcess, ["reject", "clamp"])
        XCTAssertEqual(try list(#"["clamp"]"#).limits.onExcess, ["reject"], "a machine that only says clamp still has reject")
        XCTAssertEqual(try list(#"["other"]"#).limits.onExcess, ["reject", "other"])
        XCTAssertEqual(try list("[]").limits.onExcess, ["reject"])
    }

    func testTheCheckIsReadWithWhatTheServerDidNotDo() throws {
        let c = try XCTUnwrap(LaserObjects.parseChecked(
            #"""
            {"ok":true,"applied":false,"forwarded":false,"digest_matches":false,"on_excess":"clamp","count":2,
             "overrides":[{"id":"logo","power":30.0,"passes":100},{"id":"s2","speed":4000.0,"mode":"skip","layer":"mark"},{"power":1}],
             "notes":[{"code":"PHOENIX-LASER-OBJ-POWER-ABOVE-LAYER","object":"logo","message":"brought back"},{"object":"x"}]}
            """#))
        XCTAssertFalse(c.applied)
        XCTAssertFalse(c.forwarded)
        XCTAssertEqual(c.count, 2)
        XCTAssertEqual(c.digestMatches, false)
        XCTAssertEqual(c.notes.map { $0.code }, [LaserObjects.powerAboveLayer])
        XCTAssertEqual(c.notes[0].objectId, "logo")
        XCTAssertEqual(c.notes[0].message, "brought back")
        XCTAssertEqual(c.overrides.count, 2, "a change with no identity is not one")
        XCTAssertEqual(c.overrides[0].power, 30.0)
        XCTAssertEqual(c.overrides[0].passes, 100)
        XCTAssertEqual(c.overrides[1].mode, "skip")
        XCTAssertEqual(c.overrides[1].layer, "mark")
        XCTAssertNil(try XCTUnwrap(LaserObjects.parseChecked(#"{"ok":true,"overrides":[]}"#)).digestMatches, "no digest sent, nothing said")
        XCTAssertEqual(try XCTUnwrap(LaserObjects.parseChecked(#"{"ok":true,"overrides":[{"id":"a"}]}"#)).count, 1, "the count is the changes when the server does not say it")
        XCTAssertNil(LaserObjects.parseChecked(#"{"ok":false}"#))
        XCTAssertNil(LaserObjects.parseChecked(#"{"ok":1}"#), "ok is the word true, not a number")
        XCTAssertNil(LaserObjects.parseChecked("[]"))
    }

    func testARefusalIsTheCodeAtTheStartOfTheDetailAndTheFirstObjectBetweenQuotes() throws {
        let r = try XCTUnwrap(LaserObjects.refusalOf(code: "bad_objects", detail: "PHOENIX-LASER-OBJ-POWER-ABOVE-LAYER: the power of 'logo' is over 30"))
        XCTAssertEqual(r.code, LaserObjects.powerAboveLayer)
        XCTAssertEqual(r.objectId, "logo")
        XCTAssertEqual(try XCTUnwrap(LaserObjects.refusalOf(code: "bad_objects", detail: "PHOENIX-LASER-OBJ-TOO-MANY: more than 1")).objectId, "")
        XCTAssertNil(LaserObjects.refusalOf(code: "bad_request", detail: "PHOENIX-LASER-OBJ-EMPTY: 'x'"), "another code of the server is not a rule")
        XCTAssertNil(LaserObjects.refusalOf(code: "bad_objects", detail: "something 'x'"), "a detail with no code first is not a rule")
    }

    // ---- the job

    func testTheJobIsAnObjectWithPathsAndOperations() throws {
        XCTAssertNotNil(LaserObjects.parseDrawing(LaserObjects.exampleDrawing).value)
        XCTAssertEqual(LaserObjects.parseDrawing("{").reason, "syntax")
        XCTAssertEqual(LaserObjects.parseDrawing(#"{"paths":[],"operations":[]}"#).reason, "shape")
        XCTAssertEqual(LaserObjects.parseDrawing(#"{"paths":[{"points":[]}]}"#).reason, "shape")
        XCTAssertEqual(LaserObjects.parseDrawing("[]").reason, "syntax")
        let body = try dict(LaserObjects.listBody(try XCTUnwrap(LaserObjects.parseDrawing(#"{"paths":[{"id":"a"}],"operations":[],"other":1}"#).value)))
        XCTAssertEqual(body.keys.sorted(), ["operations", "paths"])
    }

    // ---- what a person types

    func testNothingTypedIsNoChangeAndAValueOutOfItsRangeIsBadValue() {
        XCTAssertNil(LaserObjects.toOverride("a", ObjectEdit()).override)
        XCTAssertNil(LaserObjects.toOverride("a", ObjectEdit()).refusal)
        XCTAssertNil(LaserObjects.toOverride("a", ObjectEdit(power: "  ")).override)
        XCTAssertNil(LaserObjects.toOverride("a", ObjectEdit(power: "  ")).refusal)
        let control = "a" + String(Unicode.Scalar(UInt8(7))) + "b"
        let bads = [ObjectEdit(power: "0"), ObjectEdit(power: "100.5"), ObjectEdit(power: "-3"), ObjectEdit(power: "1e1"), ObjectEdit(power: "NaN"), ObjectEdit(power: "5f"),
                    ObjectEdit(speed: "0.5"), ObjectEdit(speed: "30001"), ObjectEdit(passes: "0"), ObjectEdit(passes: "2.5"), ObjectEdit(passes: "1001"), ObjectEdit(mode: "burn"),
                    ObjectEdit(layer: "a,b"), ObjectEdit(layer: String(repeating: "x", count: 65)), ObjectEdit(layer: control)]
        for bad in bads {
            let result = LaserObjects.toOverride("a", bad)
            XCTAssertEqual(result.refusal?.code, LaserObjects.badValue, "\(bad)")
            XCTAssertEqual(result.refusal?.objectId, "a")
            XCTAssertNil(result.override)
        }
    }

    func testAValueInItsRangeIsTheChangeAndAMarkOfDecimalsCanBeACommaOrAPoint() throws {
        let (o, refusal) = LaserObjects.toOverride("a", ObjectEdit(power: "12,5", speed: "700.5", passes: "3", mode: " Engrave ", layer: " MARK "))
        XCTAssertNil(refusal)
        let change = try XCTUnwrap(o)
        XCTAssertEqual(change.power, 12.5)
        XCTAssertEqual(change.speed, 700.5)
        XCTAssertEqual(change.passes, 3)
        XCTAssertEqual(change.mode, "engrave")
        XCTAssertEqual(change.layer, "mark")
        XCTAssertEqual(LaserObjects.toOverride("a", ObjectEdit(power: "100")).override?.power, 100)
        XCTAssertEqual(LaserObjects.toOverride("a", ObjectEdit(power: ".5")).override?.power, 0.5)
        XCTAssertEqual(LaserObjects.toOverride("a", ObjectEdit(passes: "1000")).override?.passes, 1000)
        XCTAssertEqual(LaserObjects.toOverride("a", ObjectEdit(speed: "30000")).override?.speed, 30000)
    }

    func testOnlyAPlainNumberIsANumberAndABigOneNeverTraps() {
        for plain in ["0", "12", "12.5", "12,5", ".5", " 7 "] { XCTAssertNotNil(LaserObjects.typed(plain), plain) }
        for text in ["", " ", ".", "12.", "1.2.3", "1,2,3", "+1", "-1", "1e3", "0x10", "1 2", "abc", "NaN", "inf", "\u{0663}"] { XCTAssertNil(LaserObjects.typed(text), text) }
        XCTAssertNil(LaserObjects.typed(String(repeating: "9", count: 400)), "a number that is not finite is not a number")
        XCTAssertEqual(LaserObjects.whole(1e30), Int.max)
        XCTAssertEqual(LaserObjects.whole(-1e30), Int.min)
        XCTAssertEqual(LaserObjects.whole(7.9), 7)
        XCTAssertEqual(LaserObjects.plain(30), "30")
        XCTAssertEqual(LaserObjects.plain(68.284), "68.284")
        XCTAssertEqual(LaserObjects.plain(1e20), String(describing: 1e20))
    }

    // ---- the limits only get harder

    func testTheMostChangesOfARequestCanOnlyBeLowered() {
        XCTAssertEqual(LaserObjects.hardenedMax(5000, ""), 1000)
        XCTAssertEqual(LaserObjects.hardenedMax(5000, "9999"), 1000)
        XCTAssertEqual(LaserObjects.hardenedMax(40, "99"), 40)
        XCTAssertEqual(LaserObjects.hardenedMax(40, "5"), 5)
        XCTAssertEqual(LaserObjects.hardenedMax(40, "0"), 1)
        XCTAssertEqual(LaserObjects.hardenedMax(40, "abc"), 40)
        XCTAssertEqual(LaserObjects.hardenedMax(0, ""), 1)
        XCTAssertEqual(LaserObjects.hardenedMax(40, String(repeating: "9", count: 30)), 40)
    }

    func testClampIsSentOnlyWhenThePersonChoseItAndTheMachineTakesIt() throws {
        XCTAssertEqual(LaserObjects.allowedExcess(try list().limits, "clamp"), "reject")
        XCTAssertEqual(LaserObjects.allowedExcess(try list(#"["reject","clamp"]"#).limits, "reject"), "reject")
        XCTAssertEqual(LaserObjects.allowedExcess(try list(#"["reject","clamp"]"#).limits, "clamp"), "clamp")
        XCTAssertEqual(LaserObjects.allowedExcess(try list(#"["reject","clamp"]"#).limits, "anything"), "reject")
    }

    // ---- the rules, before anything is sent

    private func first(_ pairs: [String: ObjectEdit], onExcess: String = "reject", most: Int = 1000, l: ObjectList? = nil) throws -> Refusal? {
        LaserObjects.previewRules(try l ?? list(), pairs, onExcess, most).first
    }

    func testChangesInsideTheRulesAreTheOnesTheServerAcceptsInTheOrderOfTheObjects() throws {
        let p = LaserObjects.previewRules(try list(), edits(("logo~2", ObjectEdit(layer: "MARK")), ("s2", ObjectEdit(speed: "4000", mode: "skip")), ("logo", ObjectEdit(power: "20", passes: "2"))), "reject")
        XCTAssertNil(p.first)
        XCTAssertTrue(p.notes.isEmpty)
        XCTAssertEqual(p.overrides.map { $0.id }, ["logo", "s2", "logo~2"])
        XCTAssertEqual(p.overrides[2].layer, "mark")
    }

    func testEveryRuleRefusesWithItsCodeAndTheObject() throws {
        func check(_ code: String, _ id: String, _ pairs: [String: ObjectEdit]) throws {
            let r = try first(pairs)
            XCTAssertEqual(r?.code, code)
            XCTAssertEqual(r?.objectId, id, code)
        }
        try check(LaserObjects.powerAboveLayer, "logo", ["logo": ObjectEdit(power: "31")])
        try check(LaserObjects.powerAboveLayer, "logo", ["logo": ObjectEdit(power: "41")])
        try check(LaserObjects.speedBelowLayer, "s2", ["s2": ObjectEdit(speed: "2999")])
        try check(LaserObjects.speedOverLimit, "s2", ["s2": ObjectEdit(speed: "6001")])
        try check(LaserObjects.passesOverLimit, "logo", ["logo": ObjectEdit(passes: "101")])
        try check(LaserObjects.unknownLayer, "logo", ["logo": ObjectEdit(layer: "zzz")])
        try check(LaserObjects.badValue, "logo", ["logo": ObjectEdit(power: "0")])
    }

    func testTheLayerAnObjectIsMovedToIsTheOneItsPowerAndSpeedAreHeldTo() throws {
        // moved to `mark` (10 % at 3000): 20 % is over the layer, 600 is under it
        XCTAssertEqual(try first(["logo": ObjectEdit(power: "20", layer: "mark")])?.code, LaserObjects.powerAboveLayer)
        XCTAssertEqual(try first(["logo": ObjectEdit(speed: "600", layer: "mark")])?.code, LaserObjects.speedBelowLayer)
        XCTAssertNil(try first(["logo": ObjectEdit(power: "10", speed: "3000", layer: "mark")]))
    }

    func testAValueThatDoesNotReadComesBeforeTheRulesOfTheLayers() throws {
        let r = try first(["logo": ObjectEdit(power: "99"), "s2": ObjectEdit(power: "0")])
        XCTAssertEqual(r?.code, LaserObjects.badValue)
        XCTAssertEqual(r?.objectId, "s2")
    }

    func testAnUnknownLayerComesBeforeThePowerAndSpeedRules() throws {
        let r = try first(["logo": ObjectEdit(power: "99"), "s2": ObjectEdit(layer: "zzz")])
        XCTAssertEqual(r?.code, LaserObjects.unknownLayer)
        XCTAssertEqual(r?.objectId, "s2")
    }

    func testMoreChangesThanTheMachineOrThePersonAllowAreRefusedAtTheOneThatIsOver() throws {
        let two = ["logo": ObjectEdit(power: "20"), "s2": ObjectEdit(speed: "4000")]
        let r = try first(two, most: 1)
        XCTAssertEqual(r?.code, LaserObjects.tooMany)
        XCTAssertEqual(r?.objectId, "s2")
        XCTAssertEqual(try first(two, l: try list(most: 1))?.code, LaserObjects.tooMany)
        XCTAssertNil(try first(two, l: try list(most: 2)))
        // a value over what the machine says is never taken: the caller cannot raise it
        XCTAssertEqual(try first(two, most: 5000, l: try list(most: 1))?.code, LaserObjects.tooMany)
    }

    func testWithClampAnExcessIsANoteAndTheValueIsBroughtBackToTheLimit() throws {
        let p = LaserObjects.previewRules(try list(#"["reject","clamp"]"#), edits(("logo", ObjectEdit(power: "35", passes: "500")), ("s2", ObjectEdit(speed: "9000"))), "clamp")
        XCTAssertNil(p.first)
        XCTAssertEqual(p.notes.map { $0.code }, [LaserObjects.powerAboveLayer, LaserObjects.passesOverLimit, LaserObjects.speedOverLimit])
        XCTAssertEqual(p.notes.map { $0.objectId }, ["logo", "logo", "s2"])
        // too slow for its layer with clamp: a note, the speed goes up to the layer
        let slow = LaserObjects.previewRules(try list(#"["reject","clamp"]"#), edits(("s2", ObjectEdit(speed: "2000"))), "clamp")
        XCTAssertNil(slow.first)
        XCTAssertEqual(slow.notes.map { $0.code }, [LaserObjects.speedBelowLayer])
    }

    func testWhatNoValueCanBringBackIsStillRefusedWithClamp() throws {
        // an object moved to a layer that is not there, and a value that is out of its range, are never clamped
        XCTAssertEqual(try first(["logo": ObjectEdit(layer: "zzz")], onExcess: "clamp")?.code, LaserObjects.unknownLayer)
        XCTAssertEqual(try first(["logo": ObjectEdit(power: "101")], onExcess: "clamp")?.code, LaserObjects.badValue)
    }

    func testThePreviewOfThePageUsesClampOnlyWhenTheMachineTakesIt() throws {
        let edit = edits(("logo", ObjectEdit(power: "35")))
        XCTAssertEqual(LaserObjects.previewOf(try list(), edit, "clamp", "").first?.code, LaserObjects.powerAboveLayer)
        XCTAssertNil(LaserObjects.previewOf(try list(#"["reject","clamp"]"#), edit, "clamp", "").first)
        XCTAssertEqual(LaserObjects.previewOf(try list(), edits(("logo", ObjectEdit(power: "20")), ("s2", ObjectEdit(speed: "4000"))), "reject", "1").first?.code, LaserObjects.tooMany)
    }

    func testTheStateOfThePageCanCheckOnlyWithAListAChangeAndNoBrokenRule() throws {
        let loaded = LoadedObjects(drawing: try drawing(), list: try list())
        XCTAssertFalse(LaserObjectsState().canCheck, "no list")
        XCTAssertNil(LaserObjectsState().preview)
        XCTAssertEqual(LaserObjectsState().drawingText, LaserObjects.exampleDrawing)
        XCTAssertFalse(LaserObjectsState(loaded: loaded).canCheck, "no change")
        XCTAssertTrue(LaserObjectsState(loaded: loaded, edits: edits(("logo", ObjectEdit(power: "20")))).canCheck)
        XCTAssertFalse(LaserObjectsState(loaded: loaded, edits: edits(("logo", ObjectEdit(power: "99")))).canCheck, "a broken rule")
        XCTAssertFalse(LaserObjectsState(loaded: loaded, edits: edits(("logo", ObjectEdit(power: "20"))), busy: true).canCheck, "busy")
    }

    // ---- the request of the check

    func testTheCheckCarriesTheJobTheChangesAndTheDigestAndOnlyTheWordsThatAreNotTheDefault() throws {
        let d = try drawing()
        let l = try list(#"["reject","clamp"]"#)
        let p = LaserObjects.previewRules(l, edits(("logo", ObjectEdit(power: "20", passes: "2")), ("s2", ObjectEdit(mode: "skip", layer: "cut"))), "reject")
        let body = try dict(LaserObjects.checkBody(d, l, p, "reject", ""))
        XCTAssertEqual(body["digest"] as? String, digest)
        XCTAssertEqual((body["paths"] as? [Any])?.count, 3)
        XCTAssertEqual((body["operations"] as? [Any])?.count, 2)
        XCTAssertNil(body["on_excess"])
        XCTAssertNil(body["max_overrides"])
        let ov = try XCTUnwrap(body["overrides"] as? [[String: Any]])
        XCTAssertEqual(ov.count, 2)
        XCTAssertEqual(Set(ov[0].keys), ["id", "power", "passes"])
        XCTAssertEqual(ov[0]["power"] as? Double, 20)
        XCTAssertEqual(Set(ov[1].keys), ["id", "mode", "layer"])
        let clamp = try dict(LaserObjects.checkBody(d, l, p, "clamp", "7"))
        XCTAssertEqual(clamp["on_excess"] as? String, "clamp")
        XCTAssertEqual(clamp["max_overrides"] as? Int, 7)
        XCTAssertNil(try dict(LaserObjects.checkBody(d, l, p, "reject", "5000"))["max_overrides"], "the most is sent only when it is lowered")
    }

    func testTheKeysOfTheRequestAreInOrderSoTheSameRequestIsTheSameText() throws {
        let d = try drawing()
        let l = try list(#"["reject","clamp"]"#)
        let p = LaserObjects.previewRules(l, edits(("logo", ObjectEdit(power: "20", passes: "2", mode: "cut", layer: "cut"))), "reject")
        let text = LaserObjects.checkBody(d, l, p, "clamp", "7")
        let order = ["\"digest\"", "\"max_overrides\"", "\"on_excess\"", "\"operations\"", "\"overrides\"", "\"paths\""].compactMap { text.range(of: $0)?.lowerBound }
        XCTAssertEqual(order.count, 6)
        XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(text, LaserObjects.checkBody(d, l, p, "clamp", "7"))
        let change = text.range(of: #"{"id":"logo","layer":"cut","mode":"cut","passes":2,"power":20}"#)
        XCTAssertNotNil(change, text)
    }

    // ---- the client against a simulated server

    private func client(retries: Int = 0) -> Eh3dApi {
        let api = Eh3dApi(origin: "http://sim.test:18200", token: "tok", settings: ConnectionSettings(retries: retries), session: ObjectsSim.session(), pause: { _ in })
        api.autoRefresh = false
        return api
    }

    func testTheClientListsTheObjectsAndChecksTheChangesByTheTwoRoutesOfTheLaserPlugin() async throws {
        let checkText = #"{"ok":true,"applied":false,"forwarded":false,"digest_matches":true,"on_excess":"reject","count":1,"overrides":[{"id":"logo","power":20.0}],"notes":[]}"#
        let listing = listText()
        ObjectsSim.reset { item in item.path.hasSuffix("/objects/check") ? (200, checkText) : (200, listing) }
        let api = client()
        let d = try drawing()
        let l = try await api.laserObjects("l1", body: LaserObjects.listBody(d))
        XCTAssertEqual(l.count, 3)
        let preview = LaserObjects.previewOf(l, edits(("logo", ObjectEdit(power: "20"))), "reject", "")
        let checked = try await api.checkLaserObjects("l1", body: LaserObjects.checkBody(d, l, preview, "reject", ""))
        XCTAssertEqual(checked.count, 1)
        XCTAssertEqual(checked.digestMatches, true)
        XCTAssertFalse(checked.applied)
        XCTAssertFalse(checked.forwarded)
        let asked = ObjectsSim.asked
        XCTAssertEqual(asked.map { "\($0.method) \($0.path)" }, ["POST /api/v1/work/machines/l1/laser/objects", "POST /api/v1/work/machines/l1/laser/objects/check"])
        XCTAssertEqual(asked.map { $0.authorization }, ["Bearer tok", "Bearer tok"])
        let body = try dict(asked[1].body)
        XCTAssertEqual(body["digest"] as? String, digest)
        let sent = try XCTUnwrap(body["overrides"] as? [[String: Any]])
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent[0]["id"] as? String, "logo")
        XCTAssertEqual(sent[0]["power"] as? Double, 20)
    }

    func testARefusedChangeComesBackAsTheCodeOfItsRuleAndTheObjectAndIsSentOnce() async throws {
        let detail = "PHOENIX-LASER-OBJ-POWER-ABOVE-LAYER: the power of 'logo' is over the layer"
        ObjectsSim.reset { _ in (422, #"{"error":"bad_objects","detail":"\#(detail)"}"#) }
        do {
            _ = try await client(retries: 3).checkLaserObjects("l1", body: "{}")
            XCTFail("a refusal must throw")
        } catch let error as ApiError {
            XCTAssertEqual(error.status, 422)
            XCTAssertEqual(error.code, "bad_objects")
            let refusal = try XCTUnwrap(LaserObjects.refusalOf(code: error.code, detail: error.detail))
            XCTAssertEqual(refusal.code, LaserObjects.powerAboveLayer)
            XCTAssertEqual(refusal.objectId, "logo")
        }
        XCTAssertEqual(ObjectsSim.asked.count, 1, "a refusal is not tried again")
    }

    func testAViewerOrAnotherPluginIsRefusedAndAnAnswerThatIsNotTheContractIsBadJson() async throws {
        ObjectsSim.reset { _ in (403, #"{"error":"forbidden","detail":"role"}"#) }
        do { _ = try await client().laserObjects("l1", body: "{}"); XCTFail("a viewer is refused") } catch let error as ApiError { XCTAssertTrue(error.forbidden) }
        ObjectsSim.reset { _ in (501, #"{"error":"not_supported","detail":"no objects"}"#) }
        do { _ = try await client().laserObjects("c1", body: "{}"); XCTFail("another plugin is refused") } catch let error as ApiError { XCTAssertEqual(error.code, "not_supported") }
        ObjectsSim.reset { _ in (200, #"{"objects":"no"}"#) }
        do { _ = try await client().laserObjects("l1", body: "{}"); XCTFail("not a list") } catch let error as ApiError { XCTAssertEqual(error.code, "bad_json") }
        do { _ = try await client().checkLaserObjects("l1", body: "{}"); XCTFail("not a check") } catch let error as ApiError { XCTAssertEqual(error.code, "bad_json") }
    }

    func testAnAnswerThatCameIsNeverSentAgainEvenWhenTheServerSaysBadGateway() async throws {
        ObjectsSim.reset { _ in (502, #"{"error":"bad_gateway"}"#) }
        do { _ = try await client(retries: 3).laserObjects("l1", body: "{}"); XCTFail("a 502 throws") } catch let error as ApiError { XCTAssertEqual(error.status, 502) }
        XCTAssertEqual(ObjectsSim.asked.count, 1, "a POST that got an answer is not sent twice")
    }
}
