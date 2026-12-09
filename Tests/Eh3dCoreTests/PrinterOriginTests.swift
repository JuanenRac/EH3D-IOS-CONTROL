// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PrinterOriginTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the one list of the printers: a printer of the list and a machine of the server with the same id stay two. Simulated answers only.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class PrinterOriginTests: XCTestCase {
    func testAListedPrinterAndAMachineWithTheSameIdStayTwo() throws {
        let body = #"{"schema":"eh3d.printers.status/1","printers":[{"id":"p1","origin":"list"},{"id":"p1","origin":"machine","machine":"p1"},{"id":"old"},{"id":"p1","origin":"machine"}]}"#
        let list = try XCTUnwrap(parsePrinters(body))
        XCTAssertEqual(list.map { $0.key }, ["list:p1", "machine:p1", "list:old"])
    }
}
