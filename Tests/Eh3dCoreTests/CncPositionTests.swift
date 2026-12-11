// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/CncPositionTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

/// The position of a CNC machine as the server says it: what is missing stays unknown, and an answer that is not a position is refused. Nothing here has talked to a machine. The same cases as the Android app.
final class CncPositionTests: XCTestCase {
    func testAFullAnswerIsRead() throws {
        let body = #"{"machine_mm":{"x":1.5,"y":-2,"z":10},"work_mm":{"x":0,"y":0.25,"z":3},"state":"Run","spindle_rpm":12000,"overrides":{"feed_pct":100,"rapid_pct":50,"spindle_pct":110},"latched":true}"#
        let p = try XCTUnwrap(CncPosition.parse(body))
        XCTAssertEqual(p.machine, Xyz(1.5, -2, 10))
        XCTAssertEqual(p.work, Xyz(0, 0.25, 3))
        XCTAssertEqual(p.state, "Run")
        XCTAssertEqual(p.spindleRpm, 12000)
        XCTAssertEqual(p.spindlePct, 110)
        XCTAssertTrue(p.latched)
    }

    func testWhatTheMachineDidNotSayIsUnknownNeverZero() throws {
        let p = try XCTUnwrap(CncPosition.parse(#"{"machine_mm":{"x":1,"y":"2","z":true}}"#))
        XCTAssertEqual(p.machine, Xyz(1, nil, nil))
        XCTAssertEqual(p.work, Xyz(nil, nil, nil))
        XCTAssertNil(p.spindleRpm)
        XCTAssertNil(p.feedPct)
        XCTAssertFalse(p.latched)
        XCTAssertEqual(CncPosition.mm(p.machine.y), "-")
        XCTAssertEqual(CncPosition.whole(p.spindleRpm), "-")
    }

    func testAnAnswerThatIsNotAPositionIsRefused() {
        for body in ["", "not json", "[]", "{}", #"{"machine_mm":5}"#, #"{"work_mm":{"x":1}}"#] { XCTAssertNil(CncPosition.parse(body), body) }
        XCTAssertNotNil(CncPosition.parse(#"{"machine_mm":{}}"#))
    }

    func testTheStateTextIsCleanedAndOnlyATrueLatchCounts() throws {
        let p = try XCTUnwrap(CncPosition.parse(#"{"machine_mm":{},"state":"Al\#u{202E}arm\n","latched":"true"}"#))
        XCTAssertEqual(p.state, "Alarm")
        XCTAssertFalse(p.latched)
    }

    func testNumbersAreShownWithThreeDecimalsAndWholePercents() {
        XCTAssertEqual(CncPosition.mm(1.5), "1.500")
        XCTAssertEqual(CncPosition.mm(-0.0006), "-0.001")
        XCTAssertEqual(CncPosition.whole(109.6), "110")
        XCTAssertEqual(CncPosition.whole(1e300), "-")
    }
}
