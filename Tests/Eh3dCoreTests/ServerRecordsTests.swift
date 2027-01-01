// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ServerRecordsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the revisions, processes, material tests, head outputs and printer files as the phone reads them (answers written for the test; nothing here has talked to a real server, head or
// printer), and that an output of a head is switched on by one call only, after the password. The same cases as the Android app. GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class ServerRecordsTests: XCTestCase {
    private let project = """
    {"id":"p1","name":"Board","owner":"ana","created":1,"head":1,"withdrawn_count":1,"deleted":false,
     "revisions":[{"number":1,"artifact_id":"a","by":"ana","at":10},{"number":2,"artifact_id":"b","by":"ana","at":20,"withdrawn":{"by":"root","at":30}}]}
    """

    func testAProjectIsReadWithItsRevisionsTheNewestFirst() throws {
        let p = try XCTUnwrap(parseSharedProject(project))
        XCTAssertEqual(p.revisions.map { $0.number }, [2, 1])
        XCTAssertEqual(p.revisions[0].withdrawnBy, "root")
        XCTAssertNil(p.revisions[1].withdrawnBy)
        XCTAssertEqual(parseSharedProjects("[\(project)]")?.count, 1)
        XCTAssertNil(parseSharedProjects("{}"))
        XCTAssertNil(parseSharedProject("{\"id\":\"p1\"}"))
    }

    func testOnlyTheOwnerOrAnAdministratorWhoMayOperateIsOfferedToWithdraw() throws {
        let p = try XCTUnwrap(parseSharedProject(project))
        XCTAssertTrue(mayWithdraw(p, user: "ana", operator: true, admin: false))
        XCTAssertTrue(mayWithdraw(p, user: "root", operator: true, admin: true))
        XCTAssertFalse(mayWithdraw(p, user: "luis", operator: true, admin: false))
        XCTAssertFalse(mayWithdraw(p, user: "ana", operator: false, admin: false))
        XCTAssertFalse(mayWithdraw(p, user: "", operator: true, admin: false))
    }

    func testProcessesAndMaterialTestsAreReadAndAnotherAnswerIsNot() throws {
        let processes = try XCTUnwrap(parseProcesses("{\"processes\":[{\"id\":\"x\",\"name\":\"Board A\",\"job\":null,\"revision\":1,\"by\":\"ana\",\"phases\":[{\"name\":\"top\",\"tasks\":[\"paste\",\"place\"],\"state\":\"going\"}]}]}"))
        XCTAssertEqual(processes[0].phases[0].tasks, ["paste", "place"])
        XCTAssertEqual(processes[0].job, "")
        let tests = try XCTUnwrap(parseMaterialTests("{\"tests\":[{\"id\":\"t\",\"material\":\"Birch\",\"kind\":\"cut\",\"power_pct\":80,\"speed_mm_min\":300,\"passes\":2,\"thickness_mm\":null}]}"))
        XCTAssertNil(tests[0].thicknessMm)
        XCTAssertEqual(tests[0].passes, 2)
        XCTAssertNil(parseProcesses("[]"))
        XCTAssertNil(parseMaterialTests("{}"))
    }

    func testTheOutputsOfAHeadAreReadAndThePhoneOnlyHasBodiesThatSwitchOff() throws {
        let outputs = try XCTUnwrap(parseHeadOutputs("{\"actuators\":[{\"id\":1,\"configured\":true,\"mode\":\"pwm\",\"percent\":40,\"timed_out\":false}],\"dispenser\":{\"configured\":true,\"phase\":\"pulsing\"}}"))
        XCTAssertEqual(outputs.actuators[0].percent, 40)
        XCTAssertEqual(outputs.dispenserPhase, "pulsing")
        XCTAssertNil(parseHeadOutputs("{\"actuators\":[]}"))
        XCTAssertEqual(HeadOff.actuator(3), "{\"actuator\":3,\"percent\":0}")
        XCTAssertEqual(HeadOff.dispenser(), "{\"action\":\"stop\"}")
    }

    func testAnOutputOfAHeadIsSwitchedOnByOneCallOnlyAfterThePassword() throws {
        let api = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/Eh3dCore/Eh3dApi.swift")
        let lines = try String(contentsOf: api, encoding: .utf8).components(separatedBy: "\n")
        let calls = lines.filter { line in line.contains("/pnp/nodes/") && ["/actuator\"", "/dispenser\"", "/selftest\""].contains { line.contains($0) } }
        XCTAssertEqual(calls.count, 2)
        XCTAssertTrue(calls.allSatisfy { $0.contains("HeadOff.") })
        XCTAssertEqual(lines.filter { $0.contains("\\(order.route)") }.count, 1)
        let start = try XCTUnwrap(lines.firstIndex { $0.contains("func headSwitchOn(") })
        let unlock = try XCTUnwrap(lines[start...].firstIndex { $0.contains("/auth/motion-unlock") })
        let sent = try XCTUnwrap(lines.firstIndex { $0.contains("\\(order.route)") })
        XCTAssertTrue(start < unlock && unlock < sent)
    }

    func testTheOrdersOfSwitchingOnCarryWhatTheServerTakes() {
        XCTAssertEqual(HeadOn.actuator(id: 2, percent: 40).body, "{\"actuator\":2,\"percent\":40}")
        XCTAssertEqual(HeadOn.pulse.body, "{\"action\":\"pulse\"}")
        XCTAssertEqual(HeadOn.prime.body, "{\"action\":\"prime\"}")
        XCTAssertNil(HeadOn.check.body)
        XCTAssertEqual(HeadOn.check.route, "selftest")
    }

    func testACheckIsPassedOnlyWhenTheNodeSaysSo() throws {
        XCTAssertTrue(try XCTUnwrap(parseHeadCheck("{\"selftest\":{\"ok\":true,\"ran\":true,\"why\":\"\",\"checks\":[{\"n\":1,\"ok\":true,\"code\":\"HEAD-T01\"}]}}")).passed)
        let failed = try XCTUnwrap(parseHeadCheck("{\"selftest\":{\"ok\":false,\"ran\":true,\"why\":\"failed\",\"checks\":[{\"n\":1,\"ok\":false,\"code\":\"HEAD-T02\"}]}}"))
        XCTAssertFalse(failed.passed)
        XCTAssertEqual(failed.failed, ["HEAD-T02"])
        XCTAssertEqual(parseHeadCheck("{\"selftest\":{\"ok\":false,\"ran\":false,\"why\":\"busy\",\"checks\":[]}}")?.failed, ["busy"])
        XCTAssertNil(parseHeadCheck("{}"))
    }

    func testThePhaseOfTheDispenserAndWhatACheckDidNotPassAreToldInWords() throws {
        let tr: (String) -> String = { "t:" + $0 }
        for phase in ["idle", "pulsing", "retracting", "priming"] { XCTAssertTrue(dispenserPhaseText(phase, tr).hasPrefix("t:"), phase) }
        XCTAssertEqual(dispenserPhaseText("a word of a newer head", tr), "a word of a newer head")
        for n in 1...5 {
            let text = headFailureText("HEAD-T0\(n)", tr)
            XCTAssertTrue(text.hasPrefix("t:") && text.hasSuffix("(HEAD-T0\(n))"), text)
        }
        for why in ["safe_state", "busy", "fault", "stopped"] { XCTAssertTrue(headFailureText(why, tr).hasPrefix("t:"), why) }
        XCTAssertEqual(headFailureText("HEAD-T99", tr), "HEAD-T99")
        XCTAssertEqual(timedOutMark(false), "")
        XCTAssertNotEqual(timedOutMark(true), "")
        XCTAssertEqual(skippedMark(3), "⚠ +3")
        let lights = try XCTUnwrap(parseHeadCheck("{\"selftest\":{\"ok\":false,\"ran\":true,\"why\":\"failed\",\"lights_ok\":false,\"lights_code\":\"HEAD-T05\",\"checks\":[{\"n\":1,\"ok\":true,\"code\":\"none\"}]}}"))
        XCTAssertFalse(lights.passed)
        XCTAssertEqual(lights.failed, ["HEAD-T05"])
    }

    func testOnlyAWholePowerFrom1To100CanBeConfirmedForAnActuator() {
        for text in ["1", "50", " 100 "] { XCTAssertTrue(headPowerValid(text), text) }
        for text in ["", "0", "101", "-5", "2.5", "abc"] { XCTAssertFalse(headPowerValid(text), text) }
    }

    func testTheFilesOfAPrinterAreReadAndANameIsNeverAPath() throws {
        let files = try XCTUnwrap(parsePrinterFiles("{\"files\":[{\"name\":\"a.3mf\",\"bytes\":2048}],\"skipped\":0,\"max_bytes\":100}"))
        XCTAssertEqual(files.files[0].bytes, 2048)
        XCTAssertEqual(files.maxBytes, 100)
        XCTAssertNil(parsePrinterFiles("{}"))
        XCTAssertEqual(safeFileName("../../x.3mf"), "x.3mf")
        XCTAssertEqual(safeFileName("c:\\dir\\x.3mf"), "x.3mf")
        XCTAssertEqual(safeFileName(".."), "printer.3mf")
        XCTAssertEqual(safeFileName("a:b?.3mf"), "ab.3mf")
        let long = safeFileName(String(repeating: "n", count: 300) + ".3mf")
        XCTAssertEqual(long.count, 100)
        XCTAssertTrue(long.hasSuffix(".3mf"))
    }
}
