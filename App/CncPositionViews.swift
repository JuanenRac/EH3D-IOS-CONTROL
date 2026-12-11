// =============================================================================
// EH3D-IOS-CONTROL - App/CncPositionViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// Where a CNC machine is, read only and only while the person keeps it open: one reading when it is opened and another each time the person asks. There is no move here (the jog has its own
/// confirmation and hold-to-run button), and nothing is read by itself.
struct CncPositionBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button {
                    if open { open = false } else { open = true; model.readPosition(w) }
                } label: { Text(open ? model.tr("Ocultar la posición") : model.tr("Ver la posición")).frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
                if open {
                    Button { model.readPosition(w) } label: { Text(model.tr("Actualizar la posición")).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                }
            }
            if open, let position = model.positions[w.id] {
                Text((position.state.isEmpty ? "-" : position.state) + (position.latched ? " · " + model.tr("Enclavada") : ""))
                    .font(.subheadline).foregroundColor(position.latched ? Forge.danger : Forge.text)
                Text(line(model.tr("Máquina"), position.machine)).font(.caption).foregroundColor(Forge.text)
                Text(line(model.tr("Pieza"), position.work)).font(.caption).foregroundColor(Forge.text)
                Text(model.trf("Husillo %s rpm", CncPosition.whole(position.spindleRpm)) + " · "
                     + model.trf("avance %s, rápido %s, husillo %s", percent(position.feedPct), percent(position.rapidPct), percent(position.spindlePct)))
                    .font(.caption).foregroundColor(Forge.dim)
            }
        }
    }

    private func line(_ label: String, _ at: Xyz) -> String { "\(label): X \(CncPosition.mm(at.x)) · Y \(CncPosition.mm(at.y)) · Z \(CncPosition.mm(at.z))" }

    private func percent(_ value: Double?) -> String { value == nil ? "-" : CncPosition.whole(value) + " %" }
}
