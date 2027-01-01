// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/Themes.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the four themes of EH3D-STUDIO (Forge, Paper, Neon, Midnight) as plain RGB numbers, so that a test without a phone can hold them and measure their contrast (the same table as the Android app).
// Forge is the look the app has always had. The other three take their colours from the variables of the themes of Studio (src/styles.css); what Studio has no variable for is derived from them.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.

import Foundation

/// The colours of one theme. `onAccent` is written on a fill of the accent, `onSignal` on a fill of danger, green or orange, `onHeld` on a held button while it acts.
public struct ThemePalette: Equatable, Sendable {
    public let background: UInt32
    public let panel: UInt32
    public let raised: UInt32
    public let accent: UInt32
    public let orange: UInt32
    public let green: UInt32
    public let blue: UInt32
    public let danger: UInt32
    public let text: UInt32
    public let dim: UInt32
    public let grid: UInt32
    public let board: UInt32
    public let table: UInt32
    public let boardSide: UInt32
    public let shaft: UInt32
    public let outline: UInt32
    public let accentBox: UInt32
    public let orangeBox: UInt32
    public let dangerBox: UInt32
    public let onDangerBox: UInt32
    public let onPrimary: UInt32
    public let onAccent: UInt32
    public let onSignal: UInt32
    public let onHeld: UInt32
    public let splashGlow: UInt32
    public let signInGlow: UInt32
}

/// The ink for a word written large on a fill of danger, green or orange: the one of the theme, or black where that one cannot be read
/// (a contrast under 4 as WCAG measures it). Colours are RGB numbers.
public func readableInk(_ fill: UInt32, _ onSignal: UInt32) -> UInt32 {
    func light(_ rgb: UInt32) -> Double {
        func part(_ shift: UInt32) -> Double {
            let c = Double((rgb >> shift) & 0xFF) / 255.0
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * part(16) + 0.7152 * part(8) + 0.0722 * part(0)
    }
    let a = light(fill), b = light(onSignal)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05) >= 4.0 ? onSignal : 0x000000
}

/// A theme: the id that is saved, whether its surfaces are light, and its colours.
public enum ThemeId: String, CaseIterable, Sendable {
    case forge, paper, neon, midnight

    /// The saved theme, else Forge.
    public static func pick(_ saved: String?) -> ThemeId { saved.flatMap { ThemeId(rawValue: $0) } ?? .forge }

    public var light: Bool { self == .paper }

    public var palette: ThemePalette {
        switch self {
        case .forge:
            return ThemePalette(
                background: 0x0F0D0B, panel: 0x171310, raised: 0x221C17, accent: 0xFFB000, orange: 0xFF5A1F,
                green: 0x9BE34A, blue: 0x4CC9F0, danger: 0xFF5470, text: 0xF4ECE0, dim: 0x9C8D7A,
                grid: 0x2B241D, board: 0x1D2B1F, table: 0x14110E, boardSide: 0x0E1710, shaft: 0x8F8372,
                outline: 0x4A3A1E, accentBox: 0x3A2A08, orangeBox: 0x3A1D0F, dangerBox: 0x3A1319, onDangerBox: 0xFFD9DD,
                onPrimary: 0x1A1100, onAccent: 0x000000, onSignal: 0xFFFFFF, onHeld: 0x000000, splashGlow: 0x3A2A08,
                signInGlow: 0x2A1E08)
        case .paper:
            return ThemePalette(
                background: 0xF4EFE4, panel: 0xFFFDF7, raised: 0xF0E9D8, accent: 0xB36B00, orange: 0xC25E00,
                green: 0x2E7D32, blue: 0x01579B, danger: 0xC62828, text: 0x2A2418, dim: 0x75694F,
                grid: 0xCDBF9F, board: 0xDDDEC7, table: 0xF0E9D8, boardSide: 0xB6C9A6, shaft: 0x75694F,
                outline: 0xCDBF9F, accentBox: 0xF1E3CB, orangeBox: 0xF4E0CB, dangerBox: 0xF5D7D2, onDangerBox: 0x2A2418,
                onPrimary: 0xFFFFFF, onAccent: 0xFFFFFF, onSignal: 0xFFFFFF, onHeld: 0xFFFFFF, splashGlow: 0xEEE2CD,
                signInGlow: 0xEFE6D4)
        case .neon:
            return ThemePalette(
                background: 0x07060D, panel: 0x0E0C1A, raised: 0x181330, accent: 0x00E5FF, orange: 0xFFD600,
                green: 0x39FFB6, blue: 0x4D8DFF, danger: 0xFF3D71, text: 0xF0ECFF, dim: 0x9A93C8,
                grid: 0x5A2CFF, board: 0x1B2B3D, table: 0x181330, boardSide: 0x225A58, shaft: 0x9A93C8,
                outline: 0x5A2CFF, accentBox: 0x0B3343, orangeBox: 0x393015, dangerBox: 0x39152A, onDangerBox: 0xF0ECFF,
                onPrimary: 0x001014, onAccent: 0x001014, onSignal: 0x07060D, onHeld: 0x07060D, splashGlow: 0x062E39,
                signInGlow: 0x06212A)
        case .midnight:
            return ThemePalette(
                background: 0x050912, panel: 0x0A1020, raised: 0x111B36, accent: 0x8DA2FF, orange: 0xFFD168,
                green: 0x7CF0A4, blue: 0x4CC9F0, danger: 0xFF7B8E, text: 0xE8ECFF, dim: 0x8E9AD8,
                grid: 0x26357F, board: 0x1C3041, table: 0x111B36, boardSide: 0x315B57, shaft: 0x8E9AD8,
                outline: 0x26357F, accentBox: 0x222A48, orangeBox: 0x36332D, dangerBox: 0x362334, onDangerBox: 0xE8ECFF,
                onPrimary: 0x050A26, onAccent: 0x050A26, onSignal: 0x050912, onHeld: 0x050912, splashGlow: 0x1D253D,
                signInGlow: 0x151B2E)
        }
    }
}
