// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/AttachmentsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import CryptoKit
import XCTest
@testable import Eh3dCore

/// The attachments of an `.eh3d` project: the cases that both phone apps walk (`attachment_cases.json`, with small projects written by another ZIP writer) and the limits of what is taken into memory.
final class AttachmentsTests: XCTestCase {
    private typealias Obj = [String: Any]

    private func cases() throws -> Obj {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases").appendingPathComponent("attachment_cases.json")
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Obj)
    }

    private func refused(_ problem: Eh3dProblem, _ name: String = "", _ block: () throws -> Void) {
        XCTAssertThrowsError(try block(), name) { XCTAssertEqual($0 as? Eh3dProblem, problem, name) }
    }

    private func hex(_ text: String) -> Data {
        let chars = Array(text)
        return Data(stride(from: 0, to: chars.count, by: 2).map { UInt8(String(chars[$0...($0 + 1)]), radix: 16)! })
    }

    /// A ZIP with these entries stored as they are.
    private func zip(_ files: [(String, Data)]) -> Data {
        func le(_ value: Int, _ count: Int) -> Data { Data((0..<count).map { UInt8((value >> (8 * $0)) & 0xff) }) }
        var local = Data()
        var central = Data()
        for (name, data) in files {
            let offset = local.count
            let n = Data(name.utf8)
            var head = le(0x04034b50, 4)
            for part in [le(0, 14), le(data.count, 4), le(data.count, 4), le(n.count, 2), le(0, 2)] { head.append(part) }
            local.append(head); local.append(n); local.append(data)
            var dir = le(0x02014b50, 4)
            for part in [le(0, 16), le(data.count, 4), le(data.count, 4), le(n.count, 2), le(0, 12), le(offset, 4)] { dir.append(part) }
            central.append(dir); central.append(n)
        }
        var out = local
        out.append(central)
        for part in [le(0x06054b50, 4), le(0, 4), le(files.count, 2), le(files.count, 2), le(central.count, 4), le(local.count, 4), le(0, 2)] { out.append(part) }
        return out
    }

    private func sha(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    private func project(_ content: Data, name: String = "a.bin") throws -> Eh3dProject {
        let id = sha(content)
        let index = #"{"schema":1,"attachments":[{"sha256":"\#(id)","name":"\#(name)","size":\#(content.count),"kind":"text"}]}"#
        return try Attachments.open(MemorySource(zip([("project.json", Data("{}".utf8)), ("attachments/index.json", Data(index.utf8)), ("attachments/blobs/\(id)/00000", content)])))
    }

    func testEverySharedContainerIsReadOrRefusedAsItSays() throws {
        let list = try XCTUnwrap(try cases()["containers"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 12)
        let problems: [String: Eh3dProblem] = ["not_zip": .notProject, "unsupported": .unsupported, "damaged": .damaged]
        for c in list {
            let name = c["name"] as? String ?? ""
            let source = MemorySource(try XCTUnwrap(Data(base64Encoded: try XCTUnwrap(c["b64"] as? String))))
            if let problem = c["problem"] as? String {
                refused(try XCTUnwrap(problems[problem]), name) { _ = try Attachments.open(source) }
                continue
            }
            let project = try Attachments.open(source)
            XCTAssertEqual(project.attachments.count, c["count"] as? Int, name)
            switch c["read"] as? String {
            case "ok": XCTAssertEqual(String(decoding: try Attachments.read(project, project.attachments[0], most: Attachments.maxText), as: UTF8.self), c["text"] as? String, name)
            case "damaged": refused(.damaged, name) { _ = try Attachments.read(project, project.attachments[0], most: Attachments.maxText) }
            default: break
            }
        }
    }

    func testEverySharedRecordIsListedAsItSays() throws {
        let list = try XCTUnwrap(try cases()["records"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 12)
        for c in list {
            let record = try XCTUnwrap(c["record"] as? Obj)
            let index = try JSONSerialization.data(withJSONObject: ["schema": 1, "attachments": [record]] as Obj)
            let all = try Attachments.readIndex(index)
            XCTAssertEqual(all.count, 1)
            let a = all[0]
            let e = try XCTUnwrap(c["expect"] as? Obj)
            let name = record["name"] as? String ?? ""
            XCTAssertEqual(a.name, e["name"] as? String, name)
            XCTAssertEqual(a.kind, e["kind"] as? String, name)
            XCTAssertEqual(a.asks, e["asks"] as? Bool, name)
            XCTAssertEqual(Attachments.view(of: a).rawValue, e["view"] as? String, name)
            XCTAssertEqual(a.url, e["url"] as? String, name)
        }
    }

    func testEverySharedNameIsMadeSafe() throws {
        for pair in try XCTUnwrap(try cases()["names"] as? [[String]]) { XCTAssertEqual(Attachments.safeName(pair[0]), pair[1], pair[0]) }
    }

    func testEverySharedPictureIsToldByItsFirstBytes() throws {
        for pair in try XCTUnwrap(try cases()["pictures"] as? [[Any]]) {
            let text = try XCTUnwrap(pair[0] as? String)
            XCTAssertEqual(Attachments.pictureType(hex(text)), pair[1] as? String, text)
        }
    }

    func testAnIndexKeepsOnlyProperRecordsAndListsAHashOnce() throws {
        let id = String(repeating: "a", count: 64)
        let records = #"[1, {"sha256":"not a hash"}, {"sha256":"\#(id)","name":"one.txt","size":-4,"kind":"text","components":[{"reference":"U3","manufacturer":"ACME","part_number":"X1"}, {}, 5]}, {"sha256":"\#(id)","name":"two.txt"}]"#
        let all = try Attachments.readIndex(Data(#"{"schema":1,"attachments":\#(records)}"#.utf8))
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].name, "one.txt")
        XCTAssertEqual(all[0].size, 0)
        XCTAssertEqual(all[0].components, ["U3 ACME X1"])
        refused(.damaged) { _ = try Attachments.readIndex(Data("not json".utf8)) }
        refused(.unsupported) { _ = try Attachments.readIndex(Data(#"{"attachments":[]}"#.utf8)) }
    }

    func testWhatIsWrittenOutHasNothingHiddenAndIsNotEndless() {
        XCTAssertEqual(Attachments.shownText("a\u{202e}b"), "a_b")
        XCTAssertEqual(Attachments.shownText(String(repeating: "y", count: 900)).count, 300)
    }

    func testASizeThatLiesAndAContentOverTheLimitAreRefused() throws {
        let source = MemorySource(zip([("project.json", Data("{}".utf8)), ("big", Data(count: 5000))]))
        let big = try XCTUnwrap(try Attachments.entries(of: source)["big"])
        XCTAssertEqual(try Attachments.readEntry(source, big, most: 5000).count, 5000)
        refused(.tooLarge) { _ = try Attachments.readEntry(source, big, most: 4999) }
        refused(.damaged, "another size") { _ = try Attachments.readEntry(source, ZipEntryInfo(method: 0, packed: 5000, size: 10, offset: big.offset), most: 5000) }
        refused(.damaged, "past the end") { _ = try Attachments.readEntry(source, ZipEntryInfo(method: 0, packed: 5000, size: 5000, offset: source.size), most: 5000) }
        refused(.damaged, "not a header") { _ = try Attachments.readEntry(source, ZipEntryInfo(method: 0, packed: 5000, size: 5000, offset: big.offset + 1), most: 5000) }
        refused(.unsupported, "unknown method") { _ = try Attachments.readEntry(source, ZipEntryInfo(method: 12, packed: 5000, size: 5000, offset: big.offset), most: 5000) }
        refused(.tooLarge, "packed far over the limit") { _ = try Attachments.readEntry(source, ZipEntryInfo(method: 8, packed: 1_000_000, size: 10, offset: big.offset), most: 5000) }
    }

    func testAZipWithTooManyEntriesOrOfTheLargeFormIsNotRead() {
        func end(_ count: Int, _ length: Int, _ start: Int) -> MemorySource {
            var b = [UInt8](repeating: 0, count: 22)
            func put(_ at: Int, _ value: Int, _ n: Int) { for i in 0..<n { b[at + i] = UInt8((value >> (8 * i)) & 0xff) } }
            put(0, 0x06054b50, 4); put(10, count, 2); put(12, length, 4); put(16, start, 4)
            return MemorySource(Data(b))
        }
        refused(.unsupported) { _ = try Attachments.entries(of: end(60001, 0, 0)) }
        refused(.unsupported) { _ = try Attachments.entries(of: end(0xffff, 0, 0)) }
        refused(.unsupported) { _ = try Attachments.entries(of: end(1, 0, 0xffff_ffff)) }
        refused(.damaged) { _ = try Attachments.entries(of: end(1, 46, 100)) }
        refused(.damaged) { _ = try Attachments.entries(of: end(1, 0, 0)) }
        refused(.notProject) { _ = try Attachments.entries(of: MemorySource(Data())) }
    }

    func testAnAttachmentOverTheLimitIsNotCopied() throws {
        let p = try project(Data(count: 100))
        var written = 0
        refused(.tooLarge) { try Attachments.copy(p, p.attachments[0], most: 99) { written += $0.count } }
        XCTAssertEqual(written, 0)
    }

    func testACheckedCopyIsLeftOnlyWhenItIsGoodAndTheFileIsReadWhereItIs() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("eh3d-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let content = Data("hello".utf8)
        let id = sha(content)
        let file = folder.appendingPathComponent("p.eh3d")
        let index = #"{"schema":1,"attachments":[{"sha256":"\#(id)","name":"n.txt","size":5,"kind":"text"}]}"#
        try zip([("project.json", Data("{}".utf8)), ("attachments/index.json", Data(index.utf8)), ("attachments/blobs/\(id)/00000", content)]).write(to: file)
        let p = try Attachments.open(try FileSource(url: file))
        let out = folder.appendingPathComponent("out", isDirectory: true)
        let copy = try Attachments.checkedCopy(p, p.attachments[0], in: out)
        XCTAssertEqual(copy.lastPathComponent, "n.txt")
        XCTAssertEqual(try Data(contentsOf: copy), content)
        try FileManager.default.removeItem(at: copy.deletingLastPathComponent())
        refused(.tooLarge) { _ = try Attachments.checkedCopy(p, p.attachments[0], in: out, most: 1) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path), [])
        XCTAssertThrowsError(try FileSource(url: folder.appendingPathComponent("none.eh3d")))
    }

    func testALongTextIsCutAtTheEndOfALine() {
        XCTAssertEqual(Attachments.textBlocks(""), [])
        XCTAssertEqual(Attachments.textBlocks("aaa\nbbb\ncc", most: 5), ["aaa", "bbb", "cc"])
        XCTAssertEqual(Attachments.textBlocks("abcdefg", most: 5), ["abcde", "fg"])
    }

    func testTheSizeIsSaidInTheUnitsAPersonReads() {
        XCTAssertEqual(Attachments.sizeText(12), "12 B")
        XCTAssertEqual(Attachments.sizeText(1536), "1.5 KiB")
        XCTAssertEqual(Attachments.sizeText(2 * 1024 * 1024), "2.0 MiB")
    }
}
