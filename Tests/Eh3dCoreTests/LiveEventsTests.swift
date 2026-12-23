// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/LiveEventsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

final class LiveEventsTests: XCTestCase {
    private func cases(_ name: String) throws -> [[String: Any]] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases/live_cases.json")
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let list = try XCTUnwrap(all[name] as? [[String: Any]])
        XCTAssertFalse(list.isEmpty)
        return list
    }

    private func number(_ c: [String: Any], _ key: String) -> Int { (c[key] as? Int) ?? -1 }

    func testTheServerSentEventsAreReadAsTheSharedCasesSay() throws {
        for c in try cases("sse") {
            var parser = SseParser()
            let got = (c["lines"] as? [String] ?? []).compactMap { parser.feed($0) }.map { [$0.name, $0.data] }
            XCTAssertEqual(got, c["events"] as? [[String]], c["name"] as? String ?? "")
        }
    }

    func testTheWaitsAndThePaceAreTheSharedOnes() throws {
        for c in try cases("wait") { XCTAssertEqual(LiveRules.reconnectMs(failures: number(c, "failures"), status: number(c, "status")), c["ms"] as? Int) }
        for c in try cases("pace") { XCTAssertEqual(LiveRules.paceMs(streamsUp: number(c, "up"), normalMs: number(c, "normal_ms")), number(c, "ms")) }
        for c in try cases("due") { XCTAssertEqual(LiveRules.due(waitedMs: number(c, "waited_ms"), paceMs: number(c, "pace_ms"), changed: c["changed"] as? Bool ?? false), c["due"] as? Bool) }
    }

    func testALostStreamIsOpenedAgainUntilTheServerHasNone() async {
        final class Log: @unchecked Sendable { var seen: [LiveSignal] = []; var waits: [Int] = []; var tries = 0 }
        let log = Log()
        await keepListening({ onMessage in
            log.tries += 1
            switch log.tries {
            case 1: throw URLError(.cannotConnectToHost)
            case 2: await onMessage(); await onMessage()
            case 3: throw ApiError(status: 503, code: "http_503", detail: "")
            default: throw ApiError(status: 404, code: "http_404", detail: "")
            }
        }, tell: { log.seen.append($0) }, pause: { log.waits.append($0) })
        XCTAssertEqual(log.seen, [.up, .change, .change, .down, .change])
        // a stream that answered starts its waits again
        XCTAssertEqual(log.waits, [1_000, 1_000, 2_000])
    }
}
