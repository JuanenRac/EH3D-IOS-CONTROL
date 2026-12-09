// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/BambuOrdersTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

/// The orders of a Bambu machine: what is open and the bodies sent. Nothing here has talked to a printer.
final class BambuOrdersTests: XCTestCase {
    func testAMachineSaysItsOpenGroupsAndCeilings() throws {
        let body = #"{"machines":[{"id":"a1","plugin":"bambu","detail":{"open_groups":["temperature"],"limits":{"nozzle_max_c":300,"bed_max_c":100,"heat_max_s":1800}}}]}"#
        let state = try XCTUnwrap(try parseWorkMachines(body).first).bambu
        XCTAssertEqual(state, BambuOrders(temperature: true, nozzleMaxC: 300, bedMaxC: 100, heatMaxS: 1800))
        XCTAssertEqual(BambuOrders.from(detail: nil), BambuOrders())
    }

    func testOnlyWholeNumbersInsideTheCeilingAreTaken() {
        XCTAssertEqual(BambuOrders.wholeWithin("300", 0, 300), 300)
        for bad in ["", "301", "-1", "2.5", "x"] { XCTAssertNil(BambuOrders.wholeWithin(bad, 0, 300), bad) }
    }

    func testEveryOrderIsConfirmedAndSwitchingAHeaterOffHasNoTime() {
        XCTAssertEqual(BambuOrders.temperatureBody(heater: "bed", targetC: 0, seconds: 60), #"{"confirm":true,"heater":"bed","target_c":0}"#)
        XCTAssertEqual(BambuOrders.temperatureBody(heater: "bed", targetC: 50, seconds: 60), #"{"confirm":true,"heater":"bed","seconds":60,"target_c":50}"#)
        XCTAssertEqual(BambuOrders.printBody(action: "stop"), #"{"action":"stop","confirm":true}"#)
    }
}
