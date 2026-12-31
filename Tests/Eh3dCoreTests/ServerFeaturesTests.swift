// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ServerFeaturesTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// A renewed certificate waits for the person, and the restart of the server that waits for a person.
import XCTest
@testable import Eh3dCore

final class ServerFeaturesTests: XCTestCase {
    private let pinA = String(repeating: "a", count: 43) + "="
    private let pinB = String(repeating: "b", count: 43) + "="
    private let pinC = String(repeating: "c", count: 43) + "="

    func testNothingOfARenewedCertificateIsKeptUntilThePersonAcceptsIt() {
        let pins = PinStore(MemoryStore())
        pins.add(pinB, for: "h")
        pins.markPublic("h")
        let decision = pins.decide(host: "H", chainPins: [pinA, pinC], systemTrusts: true)
        XCTAssertEqual(decision, .renewed(pin: pinC))
        XCTAssertFalse(pins.take(decision, host: "h", systemTrusts: true))
        XCTAssertEqual(pins.pins(for: "h"), [pinB])
        pins.accept(RenewedCertificate(host: "h", pin: pinC))
        XCTAssertEqual(pins.decide(host: "h", chainPins: [pinA, pinC], systemTrusts: true), .trusted)
    }

    func testOnlyAPublicChainOfAServerSeenWithOneCanBeARenewal() {
        let kept = MemoryStore()
        let pins = PinStore(kept)
        pins.add(pinB, for: "h")
        XCTAssertEqual(pins.decide(host: "h", chainPins: [pinA, pinC], systemTrusts: true), .mismatch)
        pins.markPublic("h")
        XCTAssertEqual(pins.decide(host: "h", chainPins: [pinA, pinC], systemTrusts: false, verifiedPins: []), .mismatch)
        pins.clear(for: "h")
        XCTAssertTrue(kept.values.isEmpty)
    }

    func testARestartThatWaitsSaysWhatItDiscardsAndTheConfirmationNamesTheJobsShown() throws {
        let shown = try XCTUnwrap(parseRestartWaiting(#"{"restart":{"id":"r1","why":"old","mark_jobs":2,"mark_age_s":600,"discards":{"jobs_known":true,"logins_end":false,"jobs":[{"id":"j1","machine":"cnc","name":"part","state":"running"}]}}}"#))
        XCTAssertEqual(shown.why, "old")
        XCTAssertEqual(shown.markJobs, 2)
        XCTAssertTrue(shown.jobsKnown)
        XCTAssertFalse(shown.loginsEnd)
        XCTAssertEqual(shown.jobs.map { $0.name }, ["part"])
        XCTAssertEqual(restartBody(shown), #"{"confirm":true,"id":"r1","jobs":["j1"]}"#)
    }

    func testNoRestartIsShownWhenNoneWaitsAndWhatIsNotSaidCountsForTheWorse() throws {
        XCTAssertNil(parseRestartWaiting(#"{"restart":null}"#))
        XCTAssertNil(parseRestartWaiting(#"{"enabled":false}"#))
        XCTAssertNil(parseRestartWaiting("not json"))
        let bare = try XCTUnwrap(parseRestartWaiting(#"{"restart":{"id":"r2"}}"#))
        XCTAssertEqual(bare.why, "damaged")
        XCTAssertNil(bare.markJobs)
        XCTAssertFalse(bare.jobsKnown)
        XCTAssertTrue(bare.loginsEnd)
    }

    func testAHeaterWithAnUnknownTargetCanBeSwitchedOff() throws {
        let machine = try XCTUnwrap(try parseWorkMachines(#"{"machines":[{"id":"m","name":"M","plugin":"printer3d","state":"idle","detail":{"temperatures":[{"name":"chamber","current_c":30},{"name":"bed","current_c":30,"target_c":0}]}}]}"#).first)
        XCTAssertEqual(MachineSafety.heatersToSwitchOff(isOperator: true, machine), ["chamber"])
    }
}
