// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/JobHoldTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - holding a drilling or routing job, the radius of the cutter and the settings the server writes in server.cfg: the rules, without a screen. Not tried on a machine.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class JobHoldTests: XCTestCase {
    private func keepJobs() throws -> Setting {
        let contract = try XCTUnwrap(parseContract(try XCTUnwrap(EmbeddedContract.bundledText())))
        return try XCTUnwrap(contract.settings.first { $0.key == "keep_jobs" })
    }

    func testTheWaitsOfAHeldDrillingJobAreLetGoWithResumeAndAToolChangeIsConfirmed() {
        for pause in [Pause(kind: "hold", tool: nil), Pause(kind: "resume", tool: nil, powerOn: true), Pause(kind: "resume", tool: nil, plunge: true)] {
            XCTAssertTrue(answersWithResume(jobKind: "drill", pause: pause))
            XCTAssertTrue(heldWithHeadClear(jobKind: "route", pause))
            XCTAssertFalse(heldWithHeadClear(jobKind: "gcode", pause))
        }
        XCTAssertFalse(answersWithResume(jobKind: "drill", pause: Pause(kind: "tool_change", tool: 2)))
        XCTAssertFalse(answersWithResume(jobKind: "route", pause: Pause(kind: "spindle_start", tool: nil)))
        XCTAssertFalse(answersWithResume(jobKind: "drill", pause: nil))
        XCTAssertTrue(answersWithResume(jobKind: "gcode", pause: nil))
        XCTAssertFalse(heldWithHeadClear(jobKind: "drill", Pause(kind: "tool_change", tool: 2)))
    }

    func testAKeyOfServerCfgIsWrittenByItsRouteWithNoConfirmWeakUnlessTheServerSaysNo() throws {
        let s = try keepJobs()
        XCTAssertEqual(s.write.via, "api")
        XCTAssertEqual(writePath(s), "/settings/values")
        XCTAssertTrue(canWriteSetting(role: "admin", s))
        XCTAssertFalse(canWriteSetting(role: "operator", s))
        XCTAssertFalse(canWriteSetting(role: "admin", s, values: ["settings_write": .bool(false)]))
        XCTAssertTrue(canWriteSetting(role: "admin", s, values: ["settings_write": .bool(true)]))
        XCTAssertEqual(writeBody(s, .int(60), confirmWeak: true), #"{"key":"keep_jobs","value":60}"#)
        XCTAssertTrue(restartRequired(#"{"key":"keep_jobs","changed":true,"restart_required":true}"#, s))
        XCTAssertFalse(restartRequired(#"{"key":"keep_jobs","changed":false,"restart_required":false}"#, s))
    }

    func testTheValuesWaitingForARestartAreReadFromTheFullContract() {
        let text = #"{"schema":"eh3d.settings.contract/1","languages":["en"],"groups":[],"settings":[],"pending_restart":{"keep_jobs":60}}"#
        XCTAssertEqual(parseLiveContract(text)?.pending, ["keep_jobs": .int(60)])
    }
}
