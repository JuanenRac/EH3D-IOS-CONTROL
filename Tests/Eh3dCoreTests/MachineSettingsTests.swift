// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/MachineSettingsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the settings of the machines in the copy of the contract: each one with its words in the eight languages, its range and which way is stricter (MachineSettingsTest.kt of Android).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class MachineSettingsTests: XCTestCase {
    private func copy() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/Eh3dCore/Resources/settings-contract.json"), encoding: .utf8)
    }

    func testTheCopyHasTheSettingsOfTheMachinesInEightLanguages() throws {
        let machines = try XCTUnwrap(parseContract(try copy())).machines
        XCTAssertTrue(machines.contains { $0.plugin == "laser" })
        for plugin in machines {
            for s in plugin.settings {
                for lang in ["en", "es", "de", "fr", "it", "ja", "zh", "pt"] {
                    XCTAssertFalse((plugin.title[lang] ?? "").isEmpty || (s.label[lang] ?? "").isEmpty || (s.help[lang] ?? "").isEmpty, "\(plugin.plugin).\(s.key) \(lang)")
                }
            }
        }
    }

    func testALimitSaysItsRangeAndWhichWayIsStricter() throws {
        let laser = try XCTUnwrap(parseContract(try copy())?.machines.first { $0.plugin == "laser" }).settings
        let power = try XCTUnwrap(laser.first { $0.key == "power_limit_pct" })
        XCTAssertEqual(power.range, "1 – 100 %")
        XCTAssertEqual(power.stricter, "lower")
        XCTAssertEqual(laser.first { $0.key == "require_enclosure_closed" }?.stricter, "true")
        XCTAssertEqual(laser.first { $0.key == "over_limit" }?.range, "reject | clamp")
    }

    func testTheFieldsOfTheBungardMachinesAreListedAndAStrictWordIsKept() throws {
        let bungard = try XCTUnwrap(parseContract(try copy())?.machines.first { $0.plugin == "bungard" }).settings
        XCTAssertEqual(bungard.first { $0.key == "spindle_guard" }?.stricter, "reject")
        XCTAssertEqual(bungard.first { $0.key == "allow_dollar" }?.stricter, "false")
        XCTAssertEqual(bungard.first { $0.key == "connection" }?.secret, true)
    }

    func testAContractWithoutTheSectionHasNoMachines() {
        XCTAssertEqual(parseContract(#"{"schema":"eh3d.settings.contract/1","groups":[],"settings":[]}"#)?.machines.count, 0)
    }
}
