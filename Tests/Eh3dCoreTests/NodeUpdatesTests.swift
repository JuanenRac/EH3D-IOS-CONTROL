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
