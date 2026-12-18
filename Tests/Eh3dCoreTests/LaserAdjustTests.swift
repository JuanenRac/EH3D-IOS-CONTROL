// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/LaserAdjustTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

/// The live adjustment of a laser job as the phone offers it: what the machine says, the percents it lets a person send and the answer. Stand-in data; nothing here has talked to a laser. The same
/// cases as the Android app.
final class LaserAdjustTests: XCTestCase {
    private let detail = #"{"live_adjust":{"enabled":true,"job":"job-7","now":{"power_pct":100,"speed_pct":100},"bounds":{"power_pct":{"min":10,"max":100},"speed_pct":{"min":100,"max":150}}}}"#

    private func live(_ text: String? = nil) throws -> LiveAdjust {
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data((text ?? detail).utf8)) as? [String: Any])
        return try XCTUnwrap(LiveAdjust.from(detail: json))
    }

    private func machine(_ plugin: String, _ detail: String) -> String { #"{"machines":[{"id":"m1","name":"Bench","plugin":"\#(plugin)","state":"busy","detail":\#(detail)}]}"# }

    func testTheMachineSaysWhetherItIsOnWhichJobAndTheBounds() throws {
        let l = try live()
        XCTAssertTrue(l.enabled); XCTAssertTrue(l.offered)
        XCTAssertEqual(l.job, "job-7")
        XCTAssertEqual(l.powerPct, 100); XCTAssertEqual(l.speedPct, 100)
        XCTAssertEqual(l.power, AdjustBound(10, 100)); XCTAssertEqual(l.speed, AdjustBound(100, 150))
    }

    func testNothingIsOfferedWhenItIsOffWhenNoJobIsActiveOrWhenTheServerSaysNothing() throws {
        XCTAssertNil(LiveAdjust.from(detail: [:]))
        XCTAssertNil(LiveAdjust.from(detail: nil))
        XCTAssertFalse(try live(#"{"live_adjust":{"enabled":false,"job":null,"now":null,"bounds":null}}"#).offered)
        XCTAssertFalse(try live(#"{"live_adjust":{"enabled":true,"job":null,"now":null,"bounds":null}}"#).offered)
        XCTAssertFalse(try live(#"{"live_adjust":{"enabled":false,"job":"j","bounds":{"power_pct":{"min":10,"max":100}}}}"#).offered)
    }

    func testTheBoundsNeverGoOutsideWhatTheServerTakes() throws {
        let wide = try live(#"{"live_adjust":{"enabled":true,"job":"j","bounds":{"power_pct":{"min":1,"max":900},"speed_pct":{"min":50,"max":5}}}}"#)
        XCTAssertEqual(wide.power, AdjustBound(10, 200))
        XCTAssertNil(wide.speed)
    }

    func testOnlyALaserMachineCarriesTheAdjustment() throws {
        XCTAssertNotNil(try parseWorkMachines(machine("laser", detail)).first?.liveAdjust)
        XCTAssertNil(try parseWorkMachines(machine("cnc", detail)).first?.liveAdjust)
        XCTAssertNil(try parseWorkMachines(machine("laser", "{}")).first?.liveAdjust)
    }

    func testTheBodyHasOnlyWhatThePersonTypedAndNoConfirm() throws {
        XCTAssertEqual(checkAdjust(power: "60", speed: "", live: try live()), .ready(body: #"{"power_pct":60}"#))
        XCTAssertEqual(checkAdjust(power: "", speed: " 120 ", live: try live()), .ready(body: #"{"speed_pct":120}"#))
        XCTAssertEqual(checkAdjust(power: "80", speed: "110", live: try live()), .ready(body: #"{"power_pct":80,"speed_pct":110}"#))
    }

    func testNothingOutsideTheBoundsOrThatIsNotWholeIsSent() throws {
        let l = try live()
        XCTAssertEqual(checkAdjust(power: "", speed: "  ", live: l), .empty)
        for bad in ["12.5", "abc", "-5", "1000", "6 0"] { XCTAssertEqual(checkAdjust(power: bad, speed: "", live: l), .refused(field: "power", problem: "not_whole"), bad) }
        XCTAssertEqual(checkAdjust(power: "9", speed: "", live: l), .refused(field: "power", problem: "below"))
        XCTAssertEqual(checkAdjust(power: "101", speed: "", live: l), .refused(field: "power", problem: "above"))
        XCTAssertEqual(checkAdjust(power: "", speed: "99", live: l), .refused(field: "speed", problem: "below"))
        XCTAssertEqual(checkAdjust(power: "", speed: "151", live: l), .refused(field: "speed", problem: "above"))
    }

    private let looseDetail = #"{"live_adjust":{"enabled":true,"job":"j","bounds":{"power_pct":{"min":10,"max":150},"speed_pct":{"min":50,"max":150}}}}"#

    func testThePhoneHasTheSameLimitsAsStudioAndMayRaiseThePowerOrSlowTheHeadInsideTheBounds() throws {
        let loose = try live(looseDetail)
        XCTAssertEqual(checkAdjust(power: "120", speed: "", live: loose), .ready(body: #"{"power_pct":120}"#))
        XCTAssertEqual(checkAdjust(power: "", speed: "80", live: loose), .ready(body: #"{"speed_pct":80}"#))
        XCTAssertEqual(checkAdjust(power: "100", speed: "100", live: loose), .ready(body: #"{"power_pct":100,"speed_pct":100}"#))
    }

    func testThePowerIsStillRefusedAboveTheServerBoundAndUnderTheFloor() throws {
        let loose = try live(looseDetail)
        XCTAssertEqual(checkAdjust(power: "151", speed: "", live: loose), .refused(field: "power", problem: "above"))
        XCTAssertEqual(checkAdjust(power: "9", speed: "", live: loose), .refused(field: "power", problem: "below"))
    }

    func testTheSpeedIsStillRefusedUnderTheServerBoundAndAboveTheCeiling() throws {
        let loose = try live(looseDetail)
        XCTAssertEqual(checkAdjust(power: "", speed: "49", live: loose), .refused(field: "speed", problem: "below"))
        XCTAssertEqual(checkAdjust(power: "", speed: "151", live: loose), .refused(field: "speed", problem: "above"))
        let wide = try live(#"{"live_adjust":{"enabled":true,"job":"j","bounds":{"power_pct":{"min":10,"max":900},"speed_pct":{"min":1,"max":900}}}}"#)
        XCTAssertEqual(checkAdjust(power: "201", speed: "", live: wide), .refused(field: "power", problem: "above"))
        XCTAssertEqual(checkAdjust(power: "", speed: "9", live: wide), .refused(field: "speed", problem: "below"))
        XCTAssertEqual(checkAdjust(power: "200", speed: "200", live: wide), .ready(body: #"{"power_pct":200,"speed_pct":200}"#))
    }

    func testTheLimitsAreTheOnesOfStudio() {
        XCTAssertEqual(LiveAdjust.floor, 10)
        XCTAssertEqual(LiveAdjust.ceil, 200)
    }

    func testThePhoneKeepsNoCeilingOfItsOwnInTheSource() throws {
        let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/Eh3dCore/LaserAdjust.swift")
        let source = try String(contentsOf: path, encoding: .utf8)
        XCTAssertFalse(source.contains("phonePowerMax")); XCTAssertFalse(source.contains("phoneSpeedMin"))
    }

    func testNothingIsOfferedWithoutTheGatesTheServerSets() throws {
        XCTAssertFalse(try live(#"{"live_adjust":{"enabled":false,"job":"j","bounds":{"power_pct":{"min":10,"max":150}}}}"#).offered)
        XCTAssertFalse(try live(#"{"live_adjust":{"enabled":true,"job":"","bounds":{"power_pct":{"min":10,"max":150}}}}"#).offered)
        XCTAssertTrue(try live(looseDetail).offered)
    }

    func testAValueWithoutBoundsIsNotSent() throws {
        let none = try live(#"{"live_adjust":{"enabled":true,"job":"j","bounds":null}}"#)
        XCTAssertEqual(checkAdjust(power: "50", speed: "", live: none), .refused(field: "power", problem: "no_bounds"))
    }

    func testTheAnswerIsReadAndATextThatIsNotAnAdjustmentIsNot() throws {
        let done = try XCTUnwrap(LiveAdjust.parseAnswer(#"{"job":"job-7","power_pct":60,"speed_pct":100,"was":{"power_pct":100,"speed_pct":100},"applied_to":"simulator"}"#))
        XCTAssertEqual(done.job, "job-7"); XCTAssertEqual(done.powerPct, 60); XCTAssertEqual(done.appliedTo, "simulator")
        XCTAssertNil(LiveAdjust.parseAnswer(#"{"ok":true}"#))
        XCTAssertNil(LiveAdjust.parseAnswer("not json"))
    }
}
