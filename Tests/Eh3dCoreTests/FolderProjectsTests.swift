// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/FolderProjectsTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// A server of the test that answers with the status and the body it is told, and writes down what it was asked. Nothing here has talked to a real server. Tests of this file run one at a time.
private final class FolderSim: URLProtocol {
    static let lock = NSLock()
    static var status = 200
    static var body = ""
    static var calls: [String] = []

    static func answer(_ status: Int, _ body: String) {
        lock.lock(); defer { lock.unlock() }
        self.status = status; self.body = body; calls = []
    }

    static var asked: [String] { lock.lock(); defer { lock.unlock() }; return calls }

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FolderSim.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        FolderSim.lock.lock()
        FolderSim.calls.append("\(request.httpMethod ?? "GET") \(url.absoluteString.replacingOccurrences(of: "http://sim.test:18201", with: "")) \(request.value(forHTTPHeaderField: "Authorization") ?? "")")
        let status = FolderSim.status
        let text = FolderSim.body
        FolderSim.lock.unlock()
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// The project files of the folder of the server as the phone reads them, read only: the cases shared with the Android app (folder_projects_cases.json: simulated answers and hostile ones), the limits,
/// the words of the card and the two requests against a stand-in of the server. The same cases as the Android app (FolderProjectsTest).
final class FolderProjectsTests: XCTestCase {
    private typealias Obj = [String: Any]

    private func shared() throws -> Obj {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases").appendingPathComponent("folder_projects_cases.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Obj)
    }

    /// What a case sends: its `raw` text, or its `input` written as JSON.
    private func sent(_ c: Obj) throws -> String {
        if let raw = c["raw"] as? String { return raw }
        let data = try JSONSerialization.data(withJSONObject: try XCTUnwrap(c["input"]), options: [.fragmentsAllowed])
        return String(decoding: data, as: UTF8.self)
    }

    private func assertBranches(_ got: [FolderBranch], _ want: [Obj], _ name: String) {
        XCTAssertEqual(got.count, want.count, name)
        for (g, w) in zip(got, want) {
            XCTAssertEqual(g.id, w["id"] as? String, name)
            XCTAssertEqual(g.app, w["app"] as? String, name)
            XCTAssertEqual(g.format, w["format"] as? String, name)
            XCTAssertEqual(g.appVersion, w["app_version"] as? String, name)
            XCTAssertEqual(g.files, (w["files"] as? NSNumber)?.intValue, name)
            XCTAssertEqual(g.hash, w["hash"] as? String, name)
            XCTAssertEqual(g.codes, w["codes"] as? [String], name)
        }
    }

    func testTheListsSharedWithTheAndroidAppAreReadTheSameWay() throws {
        let list = try XCTUnwrap(try shared()["list"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 10)
        for c in list {
            let name = c["name"] as? String ?? ""
            let read = parseFolderProjects(try sent(c))
            guard let want = c["expect"] as? Obj else { XCTAssertNil(read, name); continue }
            let got = try XCTUnwrap(read, name)
            XCTAssertEqual(got.truncated, want["truncated"] as? Bool, name)
            let rows = try XCTUnwrap(want["projects"] as? [Obj], name)
            XCTAssertEqual(got.projects.count, rows.count, name)
            for (g, w) in zip(got.projects, rows) {
                XCTAssertEqual(g.file, w["file"] as? String, name)
                XCTAssertEqual(g.name, w["name"] as? String, name)
                XCTAssertEqual(g.id, w["id"] as? String, name)
                XCTAssertEqual(g.warnings, w["warnings"] as? [String], name)
                XCTAssertEqual(g.errorCode, w["error_code"] as? String, name)
                XCTAssertEqual(g.errorMessage, w["error_message"] as? String, name)
                assertBranches(g.branches, try XCTUnwrap(w["branches"] as? [Obj], name), name)
            }
        }
    }

    func testTheBranchesSharedWithTheAndroidAppAreReadTheSameWay() throws {
        let list = try XCTUnwrap(try shared()["branches"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 4)
        for c in list {
            let name = c["name"] as? String ?? ""
            let read = parseFolderBranches(try sent(c))
            guard let want = c["expect"] as? Obj else { XCTAssertNil(read, name); continue }
            let got = try XCTUnwrap(read, name)
            XCTAssertEqual(got.id, want["id"] as? String, name)
            XCTAssertEqual(got.name, want["name"] as? String, name)
            XCTAssertEqual(got.warnings, want["warnings"] as? [String], name)
            assertBranches(got.branches, try XCTUnwrap(want["branches"] as? [Obj], name), name)
        }
    }

    func testTheViewAfterAFailureIsTheSameAsOnTheAndroidApp() throws {
        for c in try XCTUnwrap(try shared()["view_after_failure"] as? [Obj]) {
            let code = c["code"] as? String ?? ""
            XCTAssertEqual(folderViewAfterFailure(code: code), (c["view"] as? String) == "off" ? .off : .failed, code)
        }
    }

    func testAListLongerThanTheServerAllowsIsCutAndAnEmptyFolderIsAnEmptyList() throws {
        let many = (0 ..< folderMaxProjects + 100).map { #"{"file":"f\#($0).eh3d"}"# }.joined(separator: ",")
        XCTAssertEqual(try XCTUnwrap(parseFolderProjects(#"{"schema":"eh3d.project-list/1","truncated":false,"projects":[\#(many)]}"#)).projects.count, folderMaxProjects)
        let branches = (0 ..< folderMaxBranches + 50).map { #"{"id":"b\#($0)"}"# }.joined(separator: ",")
        let read = try XCTUnwrap(parseFolderProjects(#"{"schema":"eh3d.project-list/1","truncated":false,"projects":[{"file":"a.eh3d","branches":[\#(branches)]}]}"#))
        XCTAssertEqual(read.projects[0].branches.count, folderMaxBranches)
        XCTAssertEqual(try XCTUnwrap(parseFolderProjects(#"{"schema":"eh3d.project-list/1","truncated":false,"projects":[]}"#)).projects.count, 0)
    }

    func testTheListingStartsIdleAndEmptyAndKeepsTheBranchesReadAgain() {
        XCTAssertEqual(FolderListing.idle.view, .idle)
        XCTAssertTrue(FolderListing.idle.projects.isEmpty)
        XCTAssertTrue(FolderListing.idle.fresh.isEmpty)
        let branch = FolderBranch(id: "pcb", app: "pcb", format: "f", appVersion: "1", files: 1, hash: "h", codes: [])
        let next = FolderListing(.listed).withFresh("p", [branch])
        XCTAssertEqual(next.fresh["p"], [branch])
        XCTAssertEqual(next.view, .listed)
    }

    // ---- the words of the card

    func testEveryNoteOfABranchHasItsWordAndANoteThatIsNotKnownIsShownAsItIs() {
        for code in folderBranchCodes { XCTAssertNotEqual(folderCodeWord(code, { $0 }), code, code) }
        XCTAssertEqual(folderCodeWord("from_the_future", { $0 }), "from_the_future")
        XCTAssertEqual(folderCodeWord("signed", { $0 }), "Firmada")
        XCTAssertEqual(folderCodeWord("encrypted", { $0 }), "Cifrada (sin abrir)")
    }

    func testABranchLineSaysTheProgramTheCountAndTheNotes() {
        let line = folderBranchLine(FolderBranch(id: "pcb", app: "pcb", format: "f", appVersion: "0.3.0", files: 4, hash: "h", codes: ["signed", "from_the_future"]), { $0 })
        XCTAssertEqual(line, "Rama pcb · programa pcb 0.3.0 · 4 ficheros · Firmada, from_the_future")
        XCTAssertEqual(folderBranchLine(FolderBranch(id: "x", app: "-", format: "", appVersion: "", files: nil, hash: "", codes: []), { $0 }), "Rama x · programa - · - ficheros")
        XCTAssertEqual(folderBranchLine(FolderBranch(id: "x", app: "cad", format: "", appVersion: "", files: 2, hash: "", codes: []), { $0 }), "Rama x · programa cad · 2 ficheros")
    }

    // ---- the requests, against a stand-in of the server

    private func phone() -> Eh3dApi { Eh3dApi(origin: "http://sim.test:18201", token: "t_abc", settings: ConnectionSettings(retries: 0), session: FolderSim.session()) }

    func testTheListAndTheBranchesAreAskedWithOneGetEachAndNothingElseIsSent() async throws {
        let client = phone()
        FolderSim.answer(200, #"{"schema":"eh3d.project-list/1","truncated":false,"projects":[{"file":"a.eh3d","name":"A","id":"a b"}]}"#)
        let list = try await client.folderProjects()
        XCTAssertEqual(list.projects[0].id, "a b")
        XCTAssertEqual(FolderSim.asked, ["GET /api/v1/folder-projects Bearer t_abc"])
        FolderSim.answer(200, #"{"schema":"eh3d.project-list/1","id":"a b","name":"A","branches":[{"id":"pcb"}]}"#)
        let branches = try await client.folderBranches("a b")
        XCTAssertEqual(branches.branches[0].id, "pcb")
        XCTAssertEqual(FolderSim.asked, ["GET /api/v1/folder-projects/a%20b/branches Bearer t_abc"])
    }

    func testARefusalAnOlderServerOrAnotherServiceIsAnErrorWithItsCode() async {
        let cases: [(Int, String, String)] = [
            (409, #"{"error":"project_folder_off","detail":""}"#, "project_folder_off"), (500, #"{"error":"project_folder_unreadable","detail":""}"#, "project_folder_unreadable"),
            (403, #"{"error":"forbidden_scope"}"#, "forbidden_scope"), (404, #"{"error":"unknown_project","detail":"no"}"#, "unknown_project"),
            (404, "not found", "http_404"), (429, #"{"error":"queue_full"}"#, "queue_full"),
            (200, "<html>router</html>", "bad_json"), (200, "[]", "bad_json"), (200, #"{"schema":"eh3d.printers.status/1"}"#, "bad_json"),
        ]
        for (status, body, code) in cases {
            FolderSim.answer(status, body)
            do { _ = try await phone().folderProjects(); XCTFail("list: no error for \(body)") }
            catch let error as ApiError { XCTAssertEqual(error.status, status, body); XCTAssertEqual(error.code, code, body) }
            catch { XCTFail("another error: \(error)") }
            FolderSim.answer(status, body)
            do { _ = try await phone().folderBranches("a"); XCTFail("branches: no error for \(body)") }
            catch let error as ApiError { XCTAssertEqual(error.status, status, body); XCTAssertEqual(error.code, code, body) }
            catch { XCTFail("another error: \(error)") }
        }
    }
}
