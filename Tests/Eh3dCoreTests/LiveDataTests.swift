// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/LiveDataTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - old data is never shown as current, a stop of a print is never held back and the notices also tell of the other machines.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class LiveDataTests: XCTestCase {
    func testALinkWithNoFailureIsStaleOnceItsLastAnswerIsOld() {
        let link = ServerLink().succeeded(nowMs: 1_000)
        XCTAssertEqual(link.state(nowMs: 5_000), .connected)
        XCTAssertEqual(link.state(nowMs: 3_601_000), .stale)
        XCTAssertEqual(link.ageS(nowMs: 3_601_000), 3_600)
    }

    func testTheStopOfAPrintIsNotHeldBackByAPauseWithNoAnswer() {
        var gate = OrderGate()
        XCTAssertTrue(gate.take(BambuOrders.gateKey(machine: "b1", order: "print", body: BambuOrders.printBody(action: "pause")), nowMs: 0))
        XCTAssertTrue(gate.take(BambuOrders.gateKey(machine: "b1", order: "print", body: BambuOrders.printBody(action: "stop")), nowMs: 0))
    }

    func testOnlyAnAnswerThatMeansThereAreNoPluginsEmptiesTheirMachines() {
        for status in [403, 404, 501] { XCTAssertTrue(pluginListGone(status: status), "\(status)") }
        for status in [0, 429, 500, 502, 503] { XCTAssertFalse(pluginListGone(status: status), "\(status)") }
    }

    func testALatchedMachineKeepsItsStop() throws {
        let machine = try XCTUnwrap(try parseWorkMachines(#"{"machines":[{"id":"p","plugin":"printer3d","detail":{"latched":true}}]}"#).first)
        XCTAssertTrue(MachineSafety.canStop(isOperator: false, machine))
    }

    func testAPictureThatStopsComingIsToldWithItsAge() {
        XCTAssertNil(stalledVideoS(lastFrameMs: 10_000, nowMs: 11_000, cut: false))
        XCTAssertEqual(stalledVideoS(lastFrameMs: 10_000, nowMs: 15_000, cut: false), 5)
        XCTAssertEqual(stalledVideoS(lastFrameMs: 10_000, nowMs: 10_500, cut: true), 0)
        XCTAssertNil(stalledVideoS(lastFrameMs: 0, nowMs: 15_000, cut: true))
    }

    func testAReadingOfTheHeadIsOldAfterAFailureOrSomeSeconds() {
        XCTAssertFalse(readingIsOld(readAtMs: 1_000, failed: false, nowMs: 5_000))
        XCTAssertTrue(readingIsOld(readAtMs: 1_000, failed: true, nowMs: 1_500))
        XCTAssertTrue(readingIsOld(readAtMs: 1_000, failed: false, nowMs: 11_000))
    }

    func testTheDiametersOfAFileInInchesAreToldInMillimetres() throws {
        let inch = "M48\nINCH,TZ\nT1C0.0315\n%\n"
        XCTAssertEqual(try XCTUnwrap(Prepare.declaredDiameters(inch)[1]), 0.80, accuracy: 0.001)
        XCTAssertTrue(Prepare.drillUnitKnown(inch))
        XCTAssertEqual(try XCTUnwrap(Prepare.declaredDiameters("M48\nMETRIC\nT1C0.8\n%\n")[1]), 0.8, accuracy: 1e-9)
        XCTAssertFalse(Prepare.drillUnitKnown("T01C0.80\n%\n"))
    }

    private func job(_ id: String, _ state: String) -> WorkJob {
        WorkJob(id: id, machine: "p", plugin: "printer3d", name: "part", owner: "me", state: state, percent: 0, position: 0)
    }

    func testAJobOfAnotherMachineThatEndsOrFailsIsToldApartAndSoIsAnAlarm() throws {
        let calm = try parseWorkMachines(#"{"machines":[{"id":"c","name":"CNC","plugin":"cnc","detail":{}}]}"#)
        let alarm = try parseWorkMachines(#"{"machines":[{"id":"c","name":"CNC","plugin":"cnc","detail":{"state_word":"alarm"}}]}"#)
        let before = workStates(jobs: [job("a", "running"), job("b", "running")], machines: calm)
        let got = workNotices(before: before, jobs: [job("a", "done"), job("b", "failed")], machines: alarm)
        XCTAssertEqual(got.map { $0.kind }, [.ended, .failed, .alarm])
        XCTAssertTrue(workNotices(before: [:], jobs: [job("a", "done")], machines: alarm).isEmpty)
    }
}
