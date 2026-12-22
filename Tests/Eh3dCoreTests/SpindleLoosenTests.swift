// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/SpindleLoosenTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the switch of the spindle: the choice that would loosen the limit is the one that is shown to read (SpindleLoosenTest.kt of Android).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

final class SpindleLoosenTests: XCTestCase {
    func testGoingFromRejectToWarnLoosensTheLimitAndTheRestDoesNot() {
        XCTAssertTrue(guardLoosens("reject", "warn"))
        XCTAssertFalse(guardLoosens("warn", "reject"))
        XCTAssertFalse(guardLoosens("warn", "warn"))
        XCTAssertFalse(guardLoosens("reject", "reject"))
    }
}
