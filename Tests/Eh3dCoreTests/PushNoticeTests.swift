// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PushNoticeTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

/// The rules of the notices with the app closed: they are off, nothing is registered unless the build has the push service and the person switched them on, and a message says only one of the known things.
/// Nothing here has talked to Apple or to Firebase.
final class PushNoticeTests: XCTestCase {
    func testTheNoticesAreOffByDefault() {
        XCTAssertFalse(PushNotice.defaultOn)
        XCTAssertEqual(PushNotice.switchKey, "push_enabled")
    }

    func testAMessageSaysOneOfTheKnownThingsAndNothingElse() {
        XCTAssertEqual(pushEvent("node_certificate"), .nodeCertificate)
        XCTAssertEqual(pushEvent("waiting"), .waiting)
        XCTAssertEqual(pushEvent("failed"), .failed)
        XCTAssertEqual(pushEvent("finished"), .finished)
        for word in [nil, "", "Waiting", "done", "waiting "] as [String?] { XCTAssertNil(pushEvent(word), word ?? "nil") }
        XCTAssertEqual(pushEvent(userInfo: ["eh3d": "failed"]), .failed)
        XCTAssertNil(pushEvent(userInfo: ["eh3d": 3]))
        XCTAssertNil(pushEvent(userInfo: [:]))
    }

    func testThePhoneIsRegisteredOnlyWhenTheBuildHasTheServiceAndThePersonSwitchedItOnAndThereIsAToken() {
        XCTAssertTrue(PushNotice.shouldRegister(available: true, on: true, token: "abc:def-123_x"))
        XCTAssertFalse(PushNotice.shouldRegister(available: false, on: true, token: "abc"))
        XCTAssertFalse(PushNotice.shouldRegister(available: true, on: false, token: "abc"))
        XCTAssertFalse(PushNotice.shouldRegister(available: true, on: true, token: nil))
        XCTAssertFalse(PushNotice.shouldRegister(available: true, on: true, token: ""))
    }

    func testATokenWithSpacesControlsOrTooLongIsNotSent() {
        for bad in ["a b", "a\nb", "a\u{7F}", "tab\there", String(repeating: "x", count: 4097)] { XCTAssertFalse(PushNotice.plausible(bad), bad) }
        XCTAssertTrue(PushNotice.plausible(String(repeating: "x", count: 4096)))
    }

    func testTheBodyIsTheTokenAndNothingElse() {
        XCTAssertEqual(PushNotice.deviceBody(token: "abc:def"), #"{"token":"abc:def"}"#)
    }
}
