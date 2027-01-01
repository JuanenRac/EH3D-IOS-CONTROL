// =============================================================================
// EH3D-IOS-CONTROL - Tests/Eh3dCoreTests/ThemesTests.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
import Foundation
import XCTest
@testable import Eh3dCore

/// The themes are those of the case file both apps share, and each can be read: the contrast of what is written on what is measured as WCAG does it.
final class ThemesTests: XCTestCase {
    private struct ThemeCase: Decodable {
        let id: String
        let name: String
        let light: Bool
        let colors: [String: String]
    }
    private struct Cases: Decodable { let themes: [ThemeCase] }

    private func cases() throws -> [ThemeCase] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Cases/theme_cases.json")
        return try JSONDecoder().decode(Cases.self, from: Data(contentsOf: file)).themes
    }

    private func luminance(_ rgb: UInt32) -> Double {
        func part(_ shift: UInt32) -> Double {
            let v = Double((rgb >> shift) & 0xFF) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * part(16) + 0.7152 * part(8) + 0.0722 * part(0)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    func testTheThemesAreThoseOfStudioAndForgeIsTheDefault() {
        XCTAssertEqual(ThemeId.allCases.map(\.rawValue), ["forge", "paper", "neon", "midnight"])
        XCTAssertEqual(ThemeId.pick(nil), .forge)
        XCTAssertEqual(ThemeId.pick("dark"), .forge)
        for theme in ThemeId.allCases { XCTAssertEqual(ThemeId.pick(theme.rawValue), theme) }
    }

    func testTheColoursAreThoseOfTheSharedCases() throws {
        let wanted = try cases()
        XCTAssertEqual(wanted.map(\.id), ThemeId.allCases.map(\.rawValue))
        for (theme, want) in zip(ThemeId.allCases, wanted) {
            XCTAssertEqual(theme.light, want.light, want.id)
            var have: [String: String] = [:]
            for child in Mirror(reflecting: theme.palette).children {
                guard let name = child.label, let value = child.value as? UInt32 else { return XCTFail(want.id) }
                have[name] = String(format: "%06x", value)
            }
            XCTAssertEqual(have, want.colors, want.id)
        }
    }

    func testTheInkOfAWordOnASignalColourCanBeRead() {
        for theme in ThemeId.allCases {
            let p = theme.palette
            for fill in [p.danger, p.green, p.orange] {
                let ink = readableInk(fill, p.onSignal)
                XCTAssertTrue(ink == 0 || ink == p.onSignal, theme.rawValue)
                XCTAssertGreaterThanOrEqual(contrast(ink, fill), 4.0, "\(theme.rawValue) \(fill)")
            }
        }
        XCTAssertEqual(readableInk(0x000000, 0xFFFFFF), 0xFFFFFF)
        XCTAssertEqual(readableInk(0xFFFFFF, 0xFFFFFF), 0x000000)
    }

    func testWhatIsWrittenCanBeRead() {
        var poor: [String] = []
        for theme in ThemeId.allCases {
            let p = theme.palette
            func need(_ what: String, _ ink: UInt32, _ ground: UInt32, _ least: Double) {
                let got = contrast(ink, ground)
                if got < least { poor.append("\(theme.rawValue) \(what) \(got)") }
            }
            for ground in [p.background, p.panel, p.raised] {
                need("text", p.text, ground, 7)
                need("dim", p.dim, ground, 4.4)
                // the colours of the states, as Studio has them: at least what WCAG asks of large text and of signs
                for ink in [p.accent, p.orange, p.green, p.blue, p.danger] { need("state", ink, ground, 3) }
            }
            for ground in [p.accentBox, p.orangeBox] { need("box", p.text, ground, 7) }
            need("errorBox", p.onDangerBox, p.dangerBox, 7)
            need("onPrimary", p.onPrimary, p.accent, 4)
            need("onAccent", p.onAccent, p.accent, 4)
            need("onAccent dim", p.onAccent, p.dim, 4)
            need("onHeld", p.onHeld, p.danger, 4)
            need("onSignal danger", p.onSignal, p.danger, 3)
            // Forge keeps its white verdict on green and orange as it has always been
            if theme != .forge { for ground in [p.green, p.orange] { need("onSignal", p.onSignal, ground, 4) } }
            for ink in [p.accent, p.green, p.blue, p.orange] { for ground in [p.table, p.board] { need("tool", ink, ground, 3) } }
        }
        XCTAssertEqual(poor, [])
        XCTAssertGreaterThan(contrast(0x000000, 0xFFFFFF), 20.9)
    }
}
