// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/LotResultsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// The results of the lots as the phone reads them (simulated answers: no real server, factory or board).
import XCTest
@testable import Eh3dCore

final class LotResultsTests: XCTestCase {
    func testTheLotsAreReadInOrderAndEverythingButPassCountsAsFailed() throws {
        let results = try XCTUnwrap(parseLotResults(#"{"branch":"production","encrypted":false,"exists":true,"lots":{"lot-2":{"record":{"quantity":3},"units":[{"serial":"A","result":"pass"},{"serial":"B","result":"fail","operator":"OP-1"},{"serial":"C","result":"odd"}],"issues":[{"code":"solder","serial":"B"}]},"lot-1":{"record":{"quantity":1,"prototype":true,"release":"1.0"},"units":[],"issues":[]}}}"#))
        XCTAssertEqual(results.lots.map(\.lot), ["lot-1", "lot-2"])
        XCTAssertTrue(results.lots[0].prototype)
        XCTAssertEqual(results.lots[0].release, "1.0")
        let second = results.lots[1]
        XCTAssertEqual(second.quantity, 3)
        XCTAssertEqual(second.units, 3)
        XCTAssertEqual(second.failed, 2)
        XCTAssertEqual(second.failedSerials, ["B", "C"])
        XCTAssertEqual(second.issues.map(\.code), ["solder"])
    }

    func testAnotherBranchOrAnotherAnswerIsNotAListOfLots() throws {
        XCTAssertNil(parseLotResults("{}"))
        XCTAssertNil(parseLotResults(#"{"branch":"code","encrypted":false}"#))
        XCTAssertEqual(try XCTUnwrap(parseLotResults(#"{"branch":"production","encrypted":true}"#)).lots.count, 0)
    }

    func testOnlyTheEh3dFilesOfAProjectAreOffered() {
        XCTAssertEqual(parseStoreEh3dFiles(#"{"files":[{"name":"a.EH3D"},{"name":"b.txt"}]}"#), ["a.EH3D"])
        XCTAssertEqual(parseStoreProjects(#"{"items":[{"id":"p1"},{"name":"no id"}]}"#)?.map(\.name), ["p1"])
        XCTAssertNil(parseStoreProjects("{}"))
    }
}
