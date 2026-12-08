// EH3D-IOS-CONTROL - the hold-to-run button of a jog and of a test fire, and the rule of the phone's unlock: the same cases as the Android app's HoldToRunTest. Not tried on a machine.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import Eh3dCore

final class HoldToRunTests: XCTestCase {
    func testTheAnswerOfTheServerGivesTheHoldWithinItsBounds() {
        XCTAssertEqual(HoldToRun.parseTicket(#"{"hold":"h1","beat_ms":500,"max_s":60}"#), HoldTicket(hold: "h1", beatMs: 500, maxS: 60))
        XCTAssertEqual(HoldToRun.parseTicket(#"{"hold":"h2","beat_ms":99999,"max_s":1}"#), HoldTicket(hold: "h2", beatMs: 2000, maxS: 5))
        XCTAssertEqual(HoldToRun.parseTicket(#"{"hold":"h3"}"#), HoldTicket(hold: "h3", beatMs: HoldToRun.defaultBeatMs, maxS: HoldToRun.defaultMaxS))
        XCTAssertNil(HoldToRun.parseTicket(#"{"beat_ms":500}"#))
        XCTAssertNil(HoldToRun.parseTicket("not json"))
    }

    func testThePhoneBeatsTwiceInEachWindowAndLetsGoAtTheLongestTime() {
        let ticket = HoldTicket(hold: "h", beatMs: 500, maxS: 60)
        XCTAssertEqual(HoldToRun.beatEveryMs(ticket), 250)
        XCTAssertEqual(HoldToRun.beatEveryMs(HoldTicket(hold: "h", beatMs: 60, maxS: 60)), 50)
        XCTAssertFalse(HoldToRun.overdue(ticket, startedMs: 1_000, nowMs: 60_999))
        XCTAssertTrue(HoldToRun.overdue(ticket, startedMs: 1_000, nowMs: 61_000))
    }

    func testTheOrdersNameTheHoldAndOnlyCncJogsAndOnlyALaserFires() throws {
        let ask = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(HoldToRun.askBody().utf8)) as? [String: Any])
        XCTAssertEqual(ask["confirm"] as? Bool, true)
        let jog = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(HoldToRun.jogBody(axis: "x", distanceMm: -1, feed: 600, hold: "h9").utf8)) as? [String: Any])
        XCTAssertEqual(jog["axis"] as? String, "x")
        XCTAssertEqual(jog["distance_mm"] as? Double, -1)
        XCTAssertEqual(jog["hold"] as? String, "h9")
        let fire = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(HoldToRun.fireBody(powerPct: HoldToRun.firePowerPct, seconds: HoldToRun.fireSeconds, hold: "h9").utf8)) as? [String: Any])
        XCTAssertEqual(fire["hold"] as? String, "h9")
        XCTAssertLessThanOrEqual(fire["power_pct"] as? Double ?? 99, 1)
        XCTAssertTrue(HoldToRun.jogs("cnc") && !HoldToRun.jogs("laser") && !HoldToRun.jogs("printer3d"))
        XCTAssertTrue(HoldToRun.fires("laser") && !HoldToRun.fires("cnc"))
        XCTAssertEqual(HoldToRun.jogRoute, "jog")
        XCTAssertEqual(HoldToRun.fireRoute, "laser/test-fire")
    }

    func testTheUnlockIsAskedOnlyWhenSwitchedOnAndThePhoneHasAPasscode() {
        XCTAssertTrue(PhoneLock.askByDefault)
        XCTAssertTrue(PhoneLock.needed(enabled: true, deviceSecure: true))
        XCTAssertFalse(PhoneLock.needed(enabled: true, deviceSecure: false))
        XCTAssertFalse(PhoneLock.needed(enabled: false, deviceSecure: true))
    }
}
