// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/AutomationTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// The scheduled jobs and the state of a Bambu Lab printer, from the cases that the Android app walks too.
final class AutomationTests: XCTestCase {
    private typealias Obj = [String: Any]

    private func cases(_ file: String) throws -> [Obj] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases").appendingPathComponent(file)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [Obj])
    }

    private func answer(_ c: Obj) throws -> String { String(decoding: try JSONSerialization.data(withJSONObject: try XCTUnwrap(c["answer"])), as: UTF8.self) }

    func testTheScheduledJobsAreReadAsTheCasesSay() throws {
        for c in try cases("schedule_cases.json") {
            let name = c["name"] as? String ?? ""
            let read = parseSchedules(try answer(c))
            guard let expected = c["list"] as? [Obj] else { XCTAssertNil(read, name); continue }
            let list = try XCTUnwrap(read, name)
            XCTAssertEqual(list.enabled, c["enabled"] as? Bool, name)
            XCTAssertEqual(list.items.map { $0.id }, expected.compactMap { $0["id"] as? String }, name)
            for (item, want) in zip(list.items, expected) {
                XCTAssertEqual(item.name, want["name"] as? String, name)
                XCTAssertEqual(item.state, want["state"] as? String, name)
                XCTAssertEqual(scheduleStateSentence(item.state), want["sentence"] as? String, name)
                XCTAssertEqual(item.reason, want["reason"] as? String, name)
                XCTAssertEqual(scheduleReasonSentence(item.reason), want["why"] as? String, name)
                XCTAssertEqual(mayRemoveSchedule(operator: true, item), want["operator_removes"] as? Bool, name)
                XCTAssertFalse(mayRemoveSchedule(operator: false, item), name)
            }
        }
    }

    func testTheStateOfAPrinterIsReadAsTheCasesSay() throws {
        for c in try cases("bambu_state_cases.json") {
            let name = c["name"] as? String ?? ""
            let read = parseBambuReading(try answer(c))
            guard let want = c["reading"] as? Obj else { XCTAssertNil(read, name); continue }
            let r = try XCTUnwrap(read, name)
            func number(_ key: String) -> Int? { (want[key] as? NSNumber)?.intValue }
            func decimal(_ key: String) -> Double? { (want[key] as? NSNumber)?.doubleValue }
            XCTAssertEqual(r.state, want["state"] as? String, name)
            XCTAssertEqual(r.health, want["health"] as? String, name)
            XCTAssertEqual(r.evidence, want["evidence"] as? String, name)
            XCTAssertEqual(r.fresh, want["fresh"] as? Bool, name)
            XCTAssertEqual(r.ageS, number("age_s"), name)
            XCTAssertEqual(r.waitS, number("wait_s"), name)
            XCTAssertEqual(r.linkError, want["link_error"] as? String, name)
            XCTAssertEqual(bambuHealthSentence(r.health, r.linkError), want["sentence"] as? String, name)
            XCTAssertEqual(r.jobName, want["job"] as? String, name)
            XCTAssertEqual(r.progressPct, decimal("progress"), name)
            XCTAssertEqual(r.remainingS, number("remaining_s"), name)
            XCTAssertEqual(r.layer, number("layer"), name)
            XCTAssertEqual(r.layers, number("layers"), name)
            XCTAssertEqual(r.temperatures.map { $0.name }, want["temperatures"] as? [String], name)
            XCTAssertEqual(r.fanPartPct, decimal("fan_part"), name)
            XCTAssertEqual(r.fanAuxPct, decimal("fan_aux"), name)
            let trays = (want["trays"] as? [Obj] ?? []).map { "\(($0["unit"] as? NSNumber)?.intValue ?? -1)/\(($0["slot"] as? NSNumber)?.intValue ?? -1)/\($0["material"] as? String ?? "?")/\(($0["active"] as? Bool) ?? false)" }
            XCTAssertEqual(r.trays.map { "\($0.unit)/\($0.slot)/\($0.material)/\($0.active)" }, trays, name)
            let alerts = (want["alerts"] as? [Obj] ?? []).map { "\($0["severity"] as? String ?? "") \($0["code"] as? String ?? "")" }
            XCTAssertEqual(r.alerts.map { "\($0.severity) \($0.code)" }, alerts, name)
        }
    }

    func testEveryProblemOfAPrinterHasItsSentence() {
        for link in ["lost", "untrusted", "refused", "certificate_changed", "other"] { XCTAssertNotNil(bambuHealthSentence("ok", link), link) }
        XCTAssertNotNil(bambuHealthSentence("source_error", ""))
        XCTAssertNotNil(bambuHealthSentence("no_report", ""))
        XCTAssertNotNil(bambuHealthSentence("ended", ""))
        XCTAssertNil(bambuHealthSentence("ok", ""))
    }
}
