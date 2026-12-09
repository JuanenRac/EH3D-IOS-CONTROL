// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PhonePrintTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the job made from a file of the phone: it is always held, and only a text program is sent. GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class PhonePrintTests: XCTestCase {
    func testTheJobOfAFileIsHeldAndOnlyTextIsSent() throws {
        let data = Data(heldPrintBody(machine: "r1", name: "part.gcode", text: "G28\n").utf8)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(body["machine"] as? String, "r1")
        XCTAssertEqual(body["hold"] as? Bool, true)
        let request = try XCTUnwrap(body["request"] as? [String: Any])
        XCTAssertEqual(request["kind"] as? String, "print")
        XCTAssertEqual(request["text"] as? String, "G28\n")
        XCTAssertTrue(isTextProgram("G28\n"))
        XCTAssertFalse(isTextProgram("  \n"))
        XCTAssertFalse(isTextProgram("PK\u{3}\u{4}\u{0}"))
    }
}
