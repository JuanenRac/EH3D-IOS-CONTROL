// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PhoneFileTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - a program file for a CNC or laser machine: offered only when the server says so, and a job that came from a phone has no way to be authorized or started here. GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class PhoneFileTests: XCTestCase {
    func testAJobFromAPhoneIsNeverAuthorizedOrStartedFromThePhone() throws {
        let jobs = try parseWorkJobs("""
        {"items":[{"id":"a","machine":"c1","plugin":"cnc","state":"queued","toolpath_sha256":"abc","held":true,"from_phone":true},
        {"id":"b","machine":"c1","plugin":"cnc","state":"queued","toolpath_sha256":"abc"}]}
        """)
        XCTAssertFalse(MachineSafety.canStartJob(isOperator: true, jobs[0]))
        XCTAssertFalse(MachineSafety.canAuthorize(isOperator: true, jobs[0]))
        XCTAssertTrue(MachineSafety.canCancelJob(isOperator: true, jobs[0]))
        XCTAssertTrue(MachineSafety.canStartJob(isOperator: true, jobs[1]))
    }

    func testAFileIsOfferedOnlyWhenTheServerSaysSoAndTheQueueDoesNotStartByItself() throws {
        let machines = try parseWorkMachines("""
        {"machines":[{"id":"c1","plugin":"cnc","phone_file":true},{"id":"c2","plugin":"cnc"},{"id":"l1","plugin":"laser","phone_file":true},
        {"id":"l2","plugin":"laser","phone_file":true,"detail":{"auto_start":true}},{"id":"x","plugin":"pnp","phone_file":true}]}
        """)
        XCTAssertEqual(machines.filter { MachineSafety.canSendFile(isOperator: true, $0) }.map { $0.id }, ["c1", "l1"])
        XCTAssertTrue(machines.allSatisfy { !MachineSafety.canSendFile(isOperator: false, $0) })
    }

    func testTheBodyIsOnlyANameAndAText() throws {
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(phoneFileBody(name: "part.nc", text: "G0 X1\n").utf8)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["name", "text"])
    }
}
