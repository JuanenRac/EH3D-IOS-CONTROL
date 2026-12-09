// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ServerWarningsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// The warnings of a job view against the catalog of the server: the table of the app is the file docs/warning-codes.json of EH3D-SERVER, every code has its sentence in the eight languages, and the
/// view of a job keeps every warning (the twelve codes). The check against the server repository is skipped when it is not next to this one. The same cases as the Android app (ServerWarningsTest).
final class ServerWarningsTests: XCTestCase {
    private let here = URL(fileURLWithPath: #filePath)
    private var repository: URL { here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    private var tableFile: URL { repository.appendingPathComponent("Sources/Eh3dCore/Resources/warning-codes.json") }
    private var serverFile: URL { repository.deletingLastPathComponent().appendingPathComponent("EH3D-SERVER/docs/warning-codes.json") }

    /// The twelve codes of the catalog of the server.
    private let codes = [
        "compensate_without_cutter", "cutter_paths_as_sent", "far", "out_of_course", "rack_needs_v2", "rack_no_changer", "rack_unknown_field", "request_version_newer", "scale", "tiny", "too_big",
        "units_supposed",
    ]
    private let languages = ["en", "es", "it", "de", "fr", "pt", "zh", "ja"]

    override func setUpWithError() throws {
        try super.setUpWithError()
        try ServerWarnings.install(String(contentsOf: tableFile, encoding: .utf8))
    }

    func testTheTableHasTheTwelveCodesEachWithItsSentenceInTheEightLanguages() {
        XCTAssertEqual(ServerWarnings.codes().sorted(), codes.sorted())
        for code in codes {
            let sentences = languages.map { ServerWarnings.text(code, language: $0) ?? "" }
            XCTAssertTrue(sentences.allSatisfy { !$0.isEmpty }, "\(code) has a sentence in every language")
            XCTAssertGreaterThan(Set(sentences).count, 5, "\(code) is not the English sentence in every language")
        }
    }

    func testTheTableIsTheFileOfTheServerWhenItsRepositoryIsNextToThisOne() throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: serverFile.path), "the sibling folder EH3D-SERVER is not there")
        let norm = { (url: URL) throws -> String in try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n") }
        XCTAssertEqual(try norm(tableFile), try norm(serverFile), "run py -3 -I tools/sync_settings_contract.py --write")
    }

    func testEachLanguageOfTheAppReadsItsColumnAndPortugueseIsThatOfPortugal() {
        XCTAssertEqual(ServerWarnings.catalogLanguage("pt"), "pt-PT")
        XCTAssertEqual(ServerWarnings.catalogLanguage("pt-BR"), "pt-PT")
        XCTAssertEqual(ServerWarnings.catalogLanguage("sv"), "en")
        XCTAssertEqual(ServerWarnings.text("far", language: "pt"), ServerWarnings.text("far", language: "pt-br"))
        XCTAssertEqual(ServerWarnings.text("far", language: "en"), ServerWarnings.text("far", language: "sv"))
    }

    func testACodeThatTheTableDoesNotHaveHasNoSentence() {
        XCTAssertNil(ServerWarnings.text("from_the_future", language: "en"))
        XCTAssertNil(ServerWarnings.line("from_the_future", language: "en", detail: "x"))
    }

    func testAWarningThatNamesSomethingGivesTheNameAfterTheSentence() throws {
        let sentence = try XCTUnwrap(ServerWarnings.text("rack_unknown_field", language: "fr"))
        XCTAssertEqual(ServerWarnings.line("rack_unknown_field", language: "fr", detail: "shelf"), sentence + " (shelf)")
        XCTAssertEqual(ServerWarnings.line("rack_unknown_field", language: "fr"), sentence)
    }

    func testATableThatCannotBeReadLeavesTheOneThatWasThere() throws {
        ServerWarnings.ensureLoaded { throw ApiError(status: 0, code: "x", detail: "no file") }
        XCTAssertEqual(ServerWarnings.codes().count, 12)
        XCTAssertEqual(try ServerWarnings.parse("[{\"code\":\"\",\"message\":{}},{\"code\":\"x\"},5]"), [:])
        XCTAssertThrowsError(try ServerWarnings.parse("{\"far\":1}"))
    }

    func testTheViewOfAJobKeepsTheTwelveWarningsInTheOrderOfTheServerWithTheNameOfTheField() throws {
        let list = codes.map { code in
            code == "rack_unknown_field" ? ["code": code, "values": [Double](), "detail": "shelf"] as [String: Any] : ["code": code, "values": [1.5, 2.5], "axis": "X"] as [String: Any]
        }
        let view = viewOf(["kind": "route", "warnings": list])
        XCTAssertEqual(view.warnings.map { $0.code }, codes)
        XCTAssertEqual(view.warnings.first { $0.code == "rack_unknown_field" }?.detail, "shelf")
        XCTAssertEqual(view.warnings.first?.detail, "")
    }

    func testTheBundledTableOfThePackageIsTheOneThatWasCopied() throws {
        let bundled = try ServerWarnings.bundledText().replacingOccurrences(of: "\r\n", with: "\n")
        let copied = try String(contentsOf: tableFile, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
        XCTAssertEqual(bundled, copied)
    }
}
