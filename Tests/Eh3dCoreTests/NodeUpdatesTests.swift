// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/NodeUpdatesTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// The firmware updates of the drilling nodes and the settings of MQTT as the phone reads them (simulated answers: no real server, node or broker).
import XCTest
@testable import Eh3dCore

final class NodeUpdatesTests: XCTestCase {
    private let listBody = """
    {"enabled":true,"nodes":[{"id":"n1","name":"Bench","kind":"bungard","board":"s3-eth","address":"10.0.0.2:80","machine":"m1"},{"name":"no id"},{"id":"n2","kind":"aux"}],"evidence":"simulator"}
    """

    func testTheListIsReadAndANodeWithoutAnIdIsLeftOut() throws {
        let list = try XCTUnwrap(parseNodeUpdates(listBody))
        XCTAssertTrue(list.enabled)
        XCTAssertEqual(list.nodes.map(\.id), ["n1", "n2"])
        XCTAssertEqual(list.nodes[0].board, "s3-eth")
        XCTAssertEqual(list.nodes[1].name, "n2")
    }

    func testAnAnswerThatIsNotTheContractIsNotAnEmptyList() {
        XCTAssertNil(parseNodeUpdates("{}"))
        XCTAssertNil(parseNodeUpdates(#"{"enabled":"true","nodes":[]}"#))
        XCTAssertNil(parseNodeUpdates(#"{"enabled":1,"nodes":[]}"#))
        XCTAssertNil(parseNodeUpdates(#"{"enabled":true}"#))
        XCTAssertNil(parseNodeUpdates("not json"))
    }

    func testANodeThatDoesNotSayItTakesUpdatesDoesNot() throws {
        XCTAssertFalse(try XCTUnwrap(parseUpdateNodeInfo(#"{"version":"0.1.0"}"#)).takesUpdates)
        XCTAssertFalse(try XCTUnwrap(parseUpdateNodeInfo(#"{"version":"0.1.0","enabled":"true"}"#)).takesUpdates)
        XCTAssertTrue(try XCTUnwrap(parseUpdateNodeInfo(#"{"version":"0.1.0","enabled":true}"#)).takesUpdates)
        XCTAssertNil(parseUpdateNodeInfo(#"{"enabled":true}"#))
    }

    private let checkedBody = #"{"node":"n1","sha256":"\#(String(repeating: "a", count: 64))","version":"0.2.0","from_version":"0.1.0","board":"s3-eth","bytes":3,"expires_in_s":600}"#

    func testOnlyAWholeCheckOfAnImageCanBeConfirmed() throws {
        XCTAssertEqual(try XCTUnwrap(parseCheckedImage(checkedBody)).fromVersion, "0.1.0")
        XCTAssertNil(parseCheckedImage("{}"))
        XCTAssertNil(parseCheckedImage(checkedBody.replacingOccurrences(of: String(repeating: "a", count: 64), with: "a1")))
        XCTAssertNil(parseCheckedImage(checkedBody.replacingOccurrences(of: #""from_version":"0.1.0","#, with: "")))
        XCTAssertTrue(parseRestarting(#"{"ok":true,"state":"restarting"}"#))
        XCTAssertFalse(parseRestarting(#"{"ok":true}"#))
        XCTAssertFalse(parseRestarting(#"{"ok":"true","state":"restarting"}"#))
    }

    func testTheBodiesOfTheUpdateAreTheOnesOfTheContract() {
        XCTAssertEqual(imageBody(Data([1, 2, 3]), signature: "SIG"), #"{"image":"AQID","signature":"SIG"}"#)
        XCTAssertEqual(sendBody("ab", identity: Identity(password: "pw", code: " 123 456 ")), #"{"account_password":"pw","code":"123456","confirm":true,"sha256":"ab"}"#)
        XCTAssertEqual(sendBody("ab", identity: Identity(password: "pw", code: "  ")), #"{"account_password":"pw","confirm":true,"sha256":"ab"}"#)
    }

    func testOnlyARefusalOfTheIdentityKeepsTheCheckedImage() {
        for code in ["account_password_required", "account_code_required", "wrong_password", "totp_invalid", "totp_used", "throttled"] { XCTAssertTrue(keepsCheckedImage(code), code) }
        for code in ["nothing_staged", "machine_busy", "node_update_refused", "unreachable"] { XCTAssertFalse(keepsCheckedImage(code), code) }
        XCTAssertTrue(updateMayBeRunning(status: 0, neverSent: false))
        XCTAssertFalse(updateMayBeRunning(status: 0, neverSent: true))
        XCTAssertFalse(updateMayBeRunning(status: 403, neverSent: false))
    }

    func testAnHttpsNodeNeedsItsCertificateConfirmedBeforeAnUpdate() throws {
        let hash = String(repeating: "b", count: 64)
        let list = try XCTUnwrap(parseNodeUpdates(#"{"enabled":true,"nodes":[{"id":"a","scheme":"https","certificate_sha256":null},{"id":"b","scheme":"https","certificate_sha256":"\#(hash)","certificate_changed":"cc"},{"id":"c"}]}"#))
        XCTAssertEqual(list.nodes.map(\.needsCertificate), [true, false, false])
        XCTAssertEqual(list.nodes.map(\.changed), ["", "cc", ""])
        XCTAssertEqual(parseShownCertificate(#"{"shown_sha256":"\#(hash)"}"#), hash)
        XCTAssertNil(parseShownCertificate(#"{"shown_sha256":"bb"}"#))
        XCTAssertNil(parseShownCertificate("{}"))
    }

    func testTheSettingsOfMqttAreShownAndOnlyTheirSwitchIsWritten() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Eh3dCore/Resources/settings-contract.json")
        let contract = try XCTUnwrap(parseContract(try String(contentsOf: file, encoding: .utf8)))
        let mqtt = contract.settings.filter { $0.key.hasPrefix("mqtt_") }
        XCTAssertEqual(mqtt.count, 9)
        for s in mqtt { XCTAssertEqual(canWriteSetting(role: "admin", s), s.key == "mqtt_publish_enabled", s.key) }
        XCTAssertFalse(mqtt.contains { $0.secret })
        XCTAssertTrue(contract.settings.contains { $0.key == "node_update_enabled" })
    }
}
