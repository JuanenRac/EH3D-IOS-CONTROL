// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/SafetyNoticesTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Heaters, failed and slow stops, the release of a printer, huge numbers and another program picked. The screens are read as source: no test here draws them.
import XCTest
@testable import Eh3dCore

final class SafetyNoticesTests: XCTestCase {
    private func same(_ s: String) -> String { s }

    private func source(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("App").appendingPathComponent(name), encoding: .utf8)
    }

    private func machine(_ plugin: String, _ detail: String) throws -> WorkMachine {
        try XCTUnwrap(try parseWorkMachines("{\"machines\":[{\"id\":\"m\",\"name\":\"M\",\"plugin\":\"\(plugin)\",\"state\":\"idle\",\"detail\":\(detail)}]}").first)
    }

    func testAHeaterLeftOnCanBeSwitchedOffAlsoOnALatchedMachine() throws {
        let detail = #"{"latched":true,"temperatures":[{"name":"hotend","current_c":180,"target_c":200},{"name":"bed","current_c":30,"target_c":0}]}"#
        XCTAssertEqual(MachineSafety.heatersToSwitchOff(isOperator: true, try machine("printer3d", detail)), ["hotend"])
        XCTAssertEqual(MachineSafety.heatersToSwitchOff(isOperator: false, try machine("printer3d", detail)), [])
        XCTAssertEqual(MachineSafety.heatersToSwitchOff(isOperator: true, try machine("cnc", detail)), [])
        XCTAssertEqual(MachineSafety.heaterOffBody("hotend"), #"{"heater":"hotend","target_c":0}"#)
    }

    func testAHeaterTheServerSwitchedOffIsToldAndOneItCouldNotToo() throws {
        let read = try XCTUnwrap(parseNotices(#"{"notifications":[{"id":1,"kind":"printer.heaters_off","data":{"machine":"p1","sent":true}},{"id":2,"kind":"printer.heaters_off","data":{"machine":"p1","sent":false}}]}"#))
        XCTAssertEqual(noticeSentence(read[0].kind, sent: read[0].sent), "Un calentador que quedó encendido se ha apagado.")
        XCTAssertEqual(noticeSentence(read[1].kind, sent: read[1].sent), "No se ha podido apagar un calentador que quedó encendido: revise la impresora.")
    }

    func testAStopThatFailedOnTheWayHasARedLineOfItsMachine() {
        XCTAssertNotNil(stopFailureLine("CNC", status: 0, unauthorized: false, code: "", same))
        XCTAssertNotNil(stopFailureLine("CNC", status: 503, unauthorized: false, code: "", same))
        XCTAssertNotNil(stopFailureLine("CNC", status: 200, unauthorized: false, code: "bad_json", same))
        XCTAssertNil(stopFailureLine("CNC", status: 409, unauthorized: false, code: "x", same))
        XCTAssertTrue(slowStopText("CNC", same).contains("CNC"))
    }

    func testAKeptStopIsOnlySentAgainToItsOwnServer() {
        let kept = [PendingStop(machineId: "m1", atMs: 1_000, origin: "https://a")]
        XCTAssertEqual(stopsToResend(kept, nowMs: 2_000, origin: "https://a"), ["m1"])
        XCTAssertEqual(stopsToResend(kept, nowMs: 2_000, origin: "https://b"), [])
    }

    func testAPrinterThatWasNotRestartedIsSaid() {
        XCTAssertEqual(printerNotReset(#"{"released":true,"printer_reset":false,"why":"timeout"}"#), "timeout")
        XCTAssertNil(printerNotReset(#"{"released":true,"printer_reset":true}"#))
        XCTAssertNil(printerNotReset("{}"))
    }

    func testAHugeNumberOfTheServerDoesNotEndTheApp() {
        XCTAssertEqual(LaserObjects.whole(1e300), Int.max)
    }

    func testAnotherProgramStartsFromItsFirstLine() {
        XCTAssertEqual(Prepare.lineAfterPick(before: "G0 X0", line: 500), 0)
        XCTAssertEqual(Prepare.lineAfterPick(before: "", line: 500), 500)
    }

    func testTheSecretIsHiddenWhenTheAppIsNotInFront() throws {
        XCTAssertTrue(try source("TwoStepView.swift").contains("scenePhase == .active ? setup.secret"))
    }

    func testTheEndOfAStopIsAnnounced() throws {
        XCTAssertTrue(try source("AppModel.swift").contains("UIAccessibility.post"))
    }
}
