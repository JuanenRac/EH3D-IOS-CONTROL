// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/NoticesTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// The notices of the server, from the cases that the Android app walks too.
final class NoticesTests: XCTestCase {
    private typealias Obj = [String: Any]

    private func cases() throws -> [Obj] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases").appendingPathComponent("notice_cases.json")
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [Obj])
    }

    private func answer(_ c: Obj) throws -> String { String(decoding: try JSONSerialization.data(withJSONObject: try XCTUnwrap(c["answer"])), as: UTF8.self) }

    func testEveryCaseIsReadAsItSays() throws {
        for c in try cases() {
            let name = c["name"] as? String ?? ""
            let read = parseNotices(try answer(c))
            guard let expected = c["list"] as? [Obj] else { XCTAssertNil(read, name); continue }
            let list = try XCTUnwrap(read, name)
            XCTAssertEqual(list.count, expected.count, name)
            for (notice, want) in zip(list, expected) {
                XCTAssertEqual(notice.id, (want["id"] as? NSNumber)?.intValue, name)
                XCTAssertEqual(notice.name, want["name"] as? String, name)
                XCTAssertEqual(notice.machine, want["machine"] as? String, name)
                XCTAssertEqual(noticeSentence(notice.kind), want["sentence"] as? String, name)
                XCTAssertEqual(notice.read, want["read"] as? Bool, name)
            }
            XCTAssertEqual(NoticeList(items: list, loaded: true).unread, (c["unread"] as? [NSNumber])?.map { $0.intValue }, name)
        }
    }

    func testOnlyTheNoticesThatWereNamedAreMarked() throws {
        let list = try XCTUnwrap(parseNotices(try answer(try cases()[0])))
        XCTAssertEqual(NoticeList(items: list).markedRead([7]).unread, [5, 4, 2])
        XCTAssertEqual(readNoticesBody([7, 5]), "{\"ids\":[7,5]}")
    }
}
