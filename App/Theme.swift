// =============================================================================
// EH3D-IOS-CONTROL - App/Theme.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the look of the app in the chosen theme (Forge, the look of the EH3D programs, unless another is chosen; the same as the Android app) and the pieces every screen shares.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// The colours of the chosen theme; the names are those of Forge, the first one. The model sets `theme`, and the screens are made again when it changes.
enum Forge {
    static var theme: ThemeId = .forge
    static func color(_ rgb: UInt32) -> Color { Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255) }

    static var background: Color { color(theme.palette.background) }
    static var panel: Color { color(theme.palette.panel) }
    static var raised: Color { color(theme.palette.raised) }
    static var amber: Color { color(theme.palette.accent) }
    static var orange: Color { color(theme.palette.orange) }
    static var green: Color { color(theme.palette.green) }
    static var blue: Color { color(theme.palette.blue) }
    static var danger: Color { color(theme.palette.danger) }
    static var text: Color { color(theme.palette.text) }
    static var dim: Color { color(theme.palette.dim) }
    static var grid: Color { color(theme.palette.grid) }
    static var board: Color { color(theme.palette.board) }
    static var table: Color { color(theme.palette.table) }
    static var boardSide: Color { color(theme.palette.boardSide) }
    static var shaft: Color { color(theme.palette.shaft) }
    static var onAccent: Color { color(theme.palette.onAccent) }
    static var onSignal: Color { color(theme.palette.onSignal) }
    static var onHeld: Color { color(theme.palette.onHeld) }
    /// The ink of a word written large on a fill of danger, green or orange of the theme in use.
    static func ink(on fill: UInt32) -> Color { color(readableInk(fill, theme.palette.onSignal)) }
    static var palette: ThemePalette { theme.palette }
    static var splashGlow: Color { color(theme.palette.splashGlow) }
    static var signInGlow: Color { color(theme.palette.signInGlow) }
    /// The colours of the tools, as the programs on the computer paint them.
    static var tools: [Color] { [amber, green, blue, orange] }
    static func tool(_ number: Int) -> Color { tools[((number - 1) % 4 + 4) % 4] }
}

/// The filled button of the system in Forge, as it has always been; in the other themes the same shape with a label that can be read on its fill.
private struct ThemedProminentStyle: ButtonStyle {
    let danger: Bool
    func makeBody(configuration: Configuration) -> some View { Face(danger: danger, configuration: configuration) }

    private struct Face: View {
        let danger: Bool
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .padding(.horizontal, 12).padding(.vertical, 7)
                .foregroundColor(!enabled ? Forge.dim : danger ? Forge.onSignal : Forge.onAccent)
                .background(!enabled ? Forge.raised : danger ? Forge.danger : Forge.amber, in: RoundedRectangle(cornerRadius: 8))
                .opacity(configuration.isPressed ? 0.7 : 1)
        }
    }
}

extension View {
    /// `.borderedProminent`, readable in every theme; `danger` for the buttons that stop.
    @ViewBuilder func prominent(danger: Bool = false) -> some View {
        if Forge.theme == .forge { buttonStyle(.borderedProminent) } else { buttonStyle(ThemedProminentStyle(danger: danger)) }
    }
}

/// The name of a theme, the one EH3D-STUDIO gives it, in the language of the app.
func themeName(_ theme: ThemeId, _ tr: (String) -> String) -> String {
    switch theme {
    case .forge: return tr("Forge (como BUNGARD-GUI)")
    case .paper: return tr("Papel (claro)")
    case .neon: return tr("Neón")
    case .midnight: return tr("Medianoche")
    }
}

struct Card<Content: View>: View {
    var accent: Color = Forge.amber
    let content: Content
    init(accent: Color = Forge.amber, @ViewBuilder _ content: () -> Content) { self.accent = accent; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Forge.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(accent.opacity(0.35), lineWidth: 1))
    }
}

struct Title: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text.uppercased()).font(.caption2.weight(.semibold)).tracking(1.2).foregroundColor(Forge.amber) }
}

struct Pill: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text).font(.caption2.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 3)
            .background(color.opacity(0.16), in: Capsule()).overlay(Capsule().stroke(color.opacity(0.6), lineWidth: 1)).foregroundColor(color)
    }
}

/// A light that breathes slowly while `live` is true: the machine works and the screen is alive.
struct Light: View {
    let color: Color
    let live: Bool
    @State private var dim = false
    var body: some View {
        Circle().fill(color).frame(width: 10, height: 10).opacity(live && dim ? 0.45 : 1)
            .onAppear { if live { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { dim = true } } }
    }
}

struct ProgressBar: View {
    let percent: Int
    var color: Color = Forge.amber
    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Forge.grid)
                    Capsule().fill(color).frame(width: g.size.width * CGFloat(min(max(percent, 0), 100)) / 100).animation(.easeOut(duration: 0.4), value: percent)
                }
            }.frame(height: 8)
            Text("\(percent) %").font(.subheadline.weight(.semibold)).foregroundColor(Forge.text)
        }
    }
}

struct Tile: View {
    let value: String
    let name: String
    var color: Color = Forge.text
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.weight(.bold)).foregroundColor(color)
            Text(name).font(.caption).foregroundColor(Forge.dim)
        }
        .padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
        .background(Forge.raised, in: RoundedRectangle(cornerRadius: 6))
    }
}

/// The mark of the program: an amber tile with the first letter, as the apps of the other programs have theirs.
struct Eh3dLogo: View {
    var size: CGFloat = 40
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28)
            .fill(LinearGradient(colors: [Color(red: 1.0, green: 0.824, blue: 0.353), Color(red: 0.851, green: 0.541, blue: 0.0)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: size * 0.28).stroke(Forge.amber.opacity(0.4), lineWidth: max(1, size * 0.03)))
            .overlay(Text("E").font(.system(size: size * 0.55, weight: .black, design: .monospaced)).foregroundColor(Color(red: 0.102, green: 0.067, blue: 0.0)))
            .frame(width: size, height: size)
    }
}

/// A raised panel with a thin amber edge and a faint wash on its top: the container of the sign-in.
struct Panel<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [Forge.amber.opacity(0.05), .clear], startPoint: .top, endPoint: .bottom))
            .background(Forge.raised, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Forge.amber.opacity(0.35), lineWidth: 1))
    }
}
