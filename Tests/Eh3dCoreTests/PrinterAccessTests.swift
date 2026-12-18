// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/PrinterAccessTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import XCTest
@testable import Eh3dCore

/// A server of the test that answers with the status and the body it is told, and writes down what it was asked. Nothing here has talked to a real printer. Tests of this file run one at a time.
private final class AccessSim: URLProtocol {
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
        configuration.protocolClasses = [AccessSim.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        AccessSim.lock.lock()
        AccessSim.calls.append("\(request.httpMethod ?? "GET") \(url.absoluteString.replacingOccurrences(of: "http://sim.test:18200", with: "")) \(request.value(forHTTPHeaderField: "Authorization") ?? "")")
        let status = AccessSim.status
        let text = AccessSim.body
        AccessSim.lock.unlock()
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// The plain words of a printer and the history of its prints as the phone reads them, read only: the cases shared with the Android app (printer_access_cases.json: simulated answers and hostile ones), the limits
/// and the two requests against a stand-in of the server. The same cases as the Android app (PrinterAccessTest).
final class PrinterAccessTests: XCTestCase {
    private typealias Obj = [String: Any]

    private func shared() throws -> Obj {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases").appendingPathComponent("printer_access_cases.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Obj)
    }

    /// What a case sends: its `raw` text, or its `input` written as JSON.
    private func sent(_ c: Obj) throws -> String {
        if let raw = c["raw"] as? String { return raw }
        let data = try JSONSerialization.data(withJSONObject: try XCTUnwrap(c["input"]), options: [.fragmentsAllowed])
        return String(decoding: data, as: UTF8.self)
    }

    private func int(_ any: Any?) -> Int? { (any as? NSNumber)?.intValue }

    func testTheAccessCasesSharedWithTheAndroidAppAreReadTheSameWay() throws {
        let list = try XCTUnwrap(try shared()["access"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 8)
        for c in list {
            let name = c["name"] as? String ?? ""
            let read = parsePrinterAccess(try sent(c))
            guard let want = c["expect"] as? Obj else { XCTAssertNil(read, name); continue }
            let got = try XCTUnwrap(read, name)
            XCTAssertEqual(got.printer, want["printer"] as? String, name)
            XCTAssertEqual(got.name, want["name"] as? String, name)
            XCTAssertEqual(got.lang, want["lang"] as? String, name)
            XCTAssertEqual(got.state, want["state"] as? String, name)
            XCTAssertEqual(got.summary, want["summary"] as? String, name)
            XCTAssertEqual(got.urgency, want["urgency"] as? String, name)
            XCTAssertEqual(got.sound, want["sound"] as? String, name)
            XCTAssertEqual(got.speak, want["speak"] as? String, name)
            XCTAssertEqual(got.largeText, want["large_text"] as? Bool, name)
            XCTAssertEqual(got.reviewed, want["reviewed"] as? Bool, name)
            let alerts = try XCTUnwrap(want["alerts"] as? [Obj], name)
            XCTAssertEqual(got.alerts.count, alerts.count, name)
            for (g, w) in zip(got.alerts, alerts) {
                XCTAssertEqual(g.code, w["code"] as? String, name)
                XCTAssertEqual(g.urgency, w["urgency"] as? String, name)
                XCTAssertEqual(g.sound, w["sound"] as? String, name)
                XCTAssertEqual(g.plain, w["plain"] as? String, name)
            }
        }
    }

    func testTheHistoryCasesSharedWithTheAndroidAppAreReadTheSameWay() throws {
        let list = try XCTUnwrap(try shared()["history"] as? [Obj])
        XCTAssertGreaterThanOrEqual(list.count, 6)
        for c in list {
            let name = c["name"] as? String ?? ""
            let read = parsePrinterHistory(try sent(c))
            guard let want = c["expect"] as? Obj else { XCTAssertNil(read, name); continue }
            let got = try XCTUnwrap(read, name)
            XCTAssertEqual(got.printer, want["printer"] as? String, name)
            XCTAssertEqual(got.kept, int(want["kept"]), name)
            let events = try XCTUnwrap(want["events"] as? [Obj], name)
            XCTAssertEqual(got.events.count, events.count, name)
            for (g, w) in zip(got.events, events) {
                XCTAssertEqual(g.atUnix, int(w["at"]), name)
                XCTAssertEqual(g.kind, w["kind"] as? String, name)
                XCTAssertEqual(g.job, w["job"] as? String, name)
                XCTAssertEqual(g.alerts, w["alerts"] as? [String], name)
            }
        }
    }

    func testTheLimitsOfTheCaseFileAreTheOnesOfTheCode() throws {
        let file = try shared()
        let a = try XCTUnwrap(file["access_limits"] as? Obj)
        let h = try XCTUnwrap(file["history_limits"] as? Obj)
        XCTAssertEqual(int(a["alerts_kept"]), accessMaxAlerts)
        XCTAssertEqual(int(h["alerts_kept"]), accessMaxAlerts)
        let long = String(repeating: "x", count: 5000)
        let alerts = (0..<100).map { _ in ["plain": "y", "code": long, "detail": long] }
        let access = try XCTUnwrap(parsePrinterAccess(String(decoding: try JSONSerialization.data(withJSONObject: ["schema": "eh3d.printers.access/1", "summary": long, "speak": long, "alerts": alerts] as [String: Any]), as: UTF8.self)))
        XCTAssertEqual(access.summary.count, int(a["summary_kept"]))
        XCTAssertEqual(access.speak.count, int(a["speak_kept"]))
        XCTAssertEqual(access.alerts.count, int(a["alerts_kept"]))
        XCTAssertEqual(access.alerts[0].code.count, int(a["code_kept"]))
        XCTAssertEqual(access.alerts[0].detail.count, int(a["detail_kept"]))
        let events = (0..<300).map { n -> [String: Any] in ["at_unix": n, "kind": "started", "job_name": long, "alerts": (0..<50).map { "C\($0)" }] }
        let history = try XCTUnwrap(parsePrinterHistory(String(decoding: try JSONSerialization.data(withJSONObject: ["schema": "eh3d.printers.history/1", "events": events] as [String: Any]), as: UTF8.self)))
        XCTAssertEqual(history.events.count, int(h["events_kept"]))
        XCTAssertEqual(history.events[0].alerts.count, int(h["alerts_kept"]))
        XCTAssertEqual(history.events[0].job.count, int(h["job_kept"]))
    }

    func testAnUrgencyOrASoundThatIsNotKnownIsNeverCalmOrLoud() {
        XCTAssertEqual(accessUrgencies, ["none", "info", "attention", "urgent"])
        XCTAssertEqual(accessSounds, ["none", "soft", "alarm"])
        XCTAssertEqual(urgencyRank("none"), 0)
        XCTAssertEqual(urgencyRank("urgent"), 3)
        XCTAssertEqual(urgencyRank("panic"), 2)
        XCTAssertEqual(historyKinds.count, 8)
    }

    func testControlCharactersAndTheOnesThatTurnTheReadingOrderAreDropped() {
        XCTAssertEqual(cleanAccessText("a\u{0007}b\u{202E}c\u{200B}d\u{2066}e\u{0085}f", max: 100), "abcdef")
        XCTAssertEqual(cleanAccessText("abcd", max: 2), "ab")
        XCTAssertEqual(cleanAccessText("\u{1F600}\u{1F600}\u{1F600}", max: 2), "\u{1F600}\u{1F600}")
    }

    func testAServerWithoutTheRoutesIsToldApartFromAPrinterThatIsNotThere() {
        XCTAssertTrue(accessMissing(status: 404, code: "http_404"))
        XCTAssertTrue(accessMissing(status: 404, code: "not_found"))
        XCTAssertTrue(accessMissing(status: 501, code: "not_implemented"))
        XCTAssertFalse(accessMissing(status: 404, code: "unknown_printer"))
        XCTAssertFalse(accessMissing(status: 501, code: "printers_off"))
        XCTAssertFalse(accessMissing(status: 403, code: "forbidden_scope"))
        XCTAssertFalse(accessMissing(status: 0, code: "unreachable"))
    }

    // ---- the requests

    private func phone() -> Eh3dApi {
        let client = Eh3dApi(origin: "http://sim.test:18200", token: "t_abc", settings: ConnectionSettings(retries: 0), session: AccessSim.session())
        client.autoRefresh = false
        return client
    }

    func testTheWordsAndTheHistoryAreAskedWithOneGetEachWithTheLanguageAndTheLimitAndNothingElseIsSent() async throws {
        let client = phone()
        AccessSim.answer(200, #"{"schema":"eh3d.printers.access/1","printer":"a b","summary":"Printing.","urgency":"none"}"#)
        let access = try await client.printerAccess("a b", lang: "pt")
        XCTAssertEqual(access.summary, "Printing.")
        XCTAssertEqual(AccessSim.asked, ["GET /api/v1/printers/a%20b/access?lang=pt Bearer t_abc"])
        AccessSim.answer(200, #"{"schema":"eh3d.printers.history/1","printer":"a b","kept":200,"events":[]}"#)
        let history = try await client.printerHistory("a b")
        XCTAssertEqual(history.events.count, 0)
        XCTAssertEqual(AccessSim.asked, ["GET /api/v1/printers/a%20b/history?limit=\(historyAsk) Bearer t_abc"])
    }

    func testAnOlderServerARefusalOrAnotherServiceIsAnErrorWithItsCode() async {
        let cases: [(Int, String, String)] = [
            (404, "not found", "http_404"), (501, #"{"error":"printers_off","detail":"off"}"#, "printers_off"), (403, #"{"error":"forbidden_scope"}"#, "forbidden_scope"),
            (404, #"{"error":"unknown_printer","detail":"no"}"#, "unknown_printer"),
            (200, "<html>router</html>", "bad_json"), (200, "[]", "bad_json"), (200, #"{"schema":"eh3d.printers.status/1"}"#, "bad_json"),
        ]
        for (status, body, code) in cases {
            AccessSim.answer(status, body)
            do { _ = try await phone().printerAccess("a", lang: "en"); XCTFail("access: no error for \(body)") }
            catch let error as ApiError { XCTAssertEqual(error.status, status, body); XCTAssertEqual(error.code, code, body) }
            catch { XCTFail("another error: \(error)") }
            AccessSim.answer(status, body)
            do { _ = try await phone().printerHistory("a"); XCTFail("history: no error for \(body)") }
            catch let error as ApiError { XCTAssertEqual(error.status, status, body); XCTAssertEqual(error.code, code, body) }
            catch { XCTFail("another error: \(error)") }
        }
    }
}
