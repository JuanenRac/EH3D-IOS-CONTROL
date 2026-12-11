// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/BambuCertificateTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import Eh3dCore

/// The certificate of a Bambu printer that the server remembers: when the button to forget it is offered, what is sent and what the person is told. Nothing here has talked to a printer. The same cases as the Android app.
final class BambuCertificateTests: XCTestCase {
    private let here = URL(fileURLWithPath: #filePath)
    private var repository: URL { here.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }

    private func machine(_ detail: String) -> String { #"{"machines":[{"id":"a1","plugin":"bambu","detail":\#(detail)}]}"# }

    func testTheButtonIsOfferedOnlyWhenTheServerSaysItKeepsACertificate() throws {
        XCTAssertTrue(try XCTUnwrap(try parseWorkMachines(machine(#"{"access":{"certificate_remembered":true}}"#)).first).certificateRemembered)
        for detail in ["{}", #"{"access":{}}"#, #"{"access":{"certificate_remembered":false}}"#, #"{"access":{"certificate_remembered":"true"}}"#, #"{"access":{"certificate_remembered":1}}"#, #"{"access":"yes"}"#] {
            XCTAssertFalse(try XCTUnwrap(try parseWorkMachines(machine(detail)).first).certificateRemembered, detail)
        }
        XCTAssertFalse(BambuCertificate.remembered(detail: nil))
    }

    func testTheOrderIsConfirmedAndNothingElseIsSent() throws {
        XCTAssertEqual(BambuCertificate.forgetBody(), #"{"confirm":true}"#)
    }

    func testOnlyAnAnswerThatKeptNoneIsToldAsNothingToForget() {
        XCTAssertTrue(BambuCertificate.wasForgotten(answer: #"{"forgotten":true}"#))
        XCTAssertFalse(BambuCertificate.wasForgotten(answer: #"{"forgotten":false}"#))
        XCTAssertTrue(BambuCertificate.wasForgotten(answer: "{}"))
        XCTAssertTrue(BambuCertificate.wasForgotten(answer: "not json"))
    }

    func testAChangedCertificateHasItsSentenceInTheEightLanguagesAndSaysWhoCanFixIt() throws {
        let table = repository.appendingPathComponent("Sources/Eh3dCore/Resources/server-errors.json")
        try ServerErrors.install(String(contentsOf: table, encoding: .utf8))
        for language in ServerErrors.languages {
            XCTAssertFalse((ServerErrors.text("bambu_certificate_changed", language: language) ?? "").isEmpty, language)
        }
        XCTAssertTrue(try XCTUnwrap(ServerErrors.text("bambu_certificate_changed", language: "en")).contains("administrator"))
        XCTAssertTrue(try XCTUnwrap(ServerErrors.text("bambu_certificate_changed", language: "pt")).contains("impressora"))
    }

    func testTheSentencesOfTheButtonAreInEveryTable() throws {
        let phrases = [
            "Olvidar el certificado", "El certificado se ha olvidado.", "El servidor no tenía ningún certificado que olvidar.", "OLVIDAR", "No olvidar",
            "El servidor recuerda el certificado de esta impresora. Solo un administrador puede hacer que lo olvide.",
            "¿Olvidar el certificado de esta impresora? Se confiará en el siguiente que muestre.",
        ]
        for code in ["en", "it", "de", "fr", "pt", "zh", "ja"] {
            let file = repository.appendingPathComponent("Sources/Eh3dCore/Resources/i18n/\(code).json")
            let table = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: String])
            for phrase in phrases { XCTAssertFalse((table[phrase] ?? "").isEmpty, "\(code): \(phrase)") }
        }
    }
}
