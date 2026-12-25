// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/NodeVersionsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// The versions of the nodes as the phone reads them (a simulated answer: no real node has been read).
import XCTest
@testable import Eh3dCore

final class NodeVersionsTests: XCTestCase {
    func testWhatIsNotKnownStaysUnknownAndANewStateIsNeverAGoodOne() throws {
        let nodes = try parseNodeVersions("""
        {"nodes":[{"kind":"feeder","id":"f1","name":"Left","version":"0.1.7","expected":"0.1.8","state":"behind","notice":true},
        {"kind":"drill_head","id":"cnc-1","version":null,"expected":null,"state":"newer_thing"},{"kind":"toaster","id":"x"},{"kind":"head"}],"update":"at_the_node"}
        """)
        XCTAssertEqual(nodes.map(\.id), ["f1", "cnc-1"])
        XCTAssertEqual(nodes[0].state, "behind")
        XCTAssertTrue(nodes[0].notice)
        XCTAssertNil(nodes[1].version)
        XCTAssertNil(nodes[1].expected)
        XCTAssertEqual(nodes[1].name, "cnc-1")
        XCTAssertEqual(nodes[1].state, "unknown")
    }

    func testAnAnswerWithoutTheListIsEmpty() throws {
        XCTAssertEqual(try parseNodeVersions("{}").count, 0)
    }
}
