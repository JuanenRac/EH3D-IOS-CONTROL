// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/TwoStepTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// Two-step sign-in: the cases shared with the Android app and the answers of the routes of the account. What the client sends is in ApiClientTests.
final class TwoStepTests: XCTestCase {
    private func cases(_ key: String) throws -> [[String: Any]] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases/totp_cases.json")
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        return try XCTUnwrap(root[key] as? [[String: Any]])
    }

    func testTheSignInAsksForTheCodeAsTheSharedCasesSay() throws {
        for c in try cases("refusals") {
            let asks = TwoStep.asksCode(asking: try XCTUnwrap(c["asking"] as? Bool), status: try XCTUnwrap(c["status"] as? Int), code: try XCTUnwrap(c["code"] as? String))
            XCTAssertEqual(asks, try XCTUnwrap(c["asks"] as? Bool), "\(c)")
        }
    }

    func testATypedCodeIsSentAsTheSharedCasesSay() throws {
        for c in try cases("codes") { XCTAssertEqual(TwoStep.clean(try XCTUnwrap(c["typed"] as? String)), try XCTUnwrap(c["sent"] as? String), "\(c)") }
    }

    func testTheAnswersOfTheAccountRoutes() {
        XCTAssertEqual(TwoStep.parseStatus(#"{"enabled":true,"recovery_left":7}"#), TwoStepStatus(enabled: true, recoveryLeft: 7))
        XCTAssertNil(TwoStep.parseStatus(#"{"recovery_left":1}"#))
        XCTAssertEqual(TwoStep.parseSetup(#"{"secret":"ABCD","uri":"otpauth://totp/x"}"#), TwoStepSetup(secret: "ABCD", uri: "otpauth://totp/x"))
        XCTAssertEqual(TwoStep.parseSetup(#"{"secret":"ABCD","uri":"https://example.org"}"#)?.uri, "")
        XCTAssertNil(TwoStep.parseSetup(#"{"uri":"otpauth://x"}"#))
        XCTAssertEqual(TwoStep.parseRecovery(#"{"recovery_codes":["aaaa-bbbb-cccc-dddd"]}"#), ["aaaa-bbbb-cccc-dddd"])
        XCTAssertNil(TwoStep.parseRecovery(#"{"recovery_codes":[]}"#))
    }
}
