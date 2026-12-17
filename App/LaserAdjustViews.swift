// =============================================================================
// EH3D-IOS-CONTROL - App/LaserAdjustViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// The adjustment of a laser job that runs or is held, for an operator: it is drawn only while the machine says the adjustment is on and a job is active. Whole percents of what the job was planned
/// with, inside the bounds the server gave and the lower ceiling of the phone (never more power, never a slower head: that is done in Studio). The server decides in the end. Simulator only.
struct LaserAdjustBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var power = ""
    @State private var speed = ""
    @State private var problem = ""

    var body: some View {
        if model.canOperate, let live = w.liveAdjust {
            VStack(alignment: .leading, spacing: 8) {
                Title(model.tr("Ajuste del trabajo láser"))
                if !live.enabled {
                    Text(model.tr("El ajuste de un trabajo láser en marcha está apagado en el servidor (laser_live_adjust, solo en server.cfg).")).font(.caption).foregroundColor(Forge.dim)
                } else if !live.offered {
                    Text(model.tr("No hay ningún trabajo en marcha ni retenido en esta máquina.")).font(.caption).foregroundColor(Forge.dim)
                } else {
                    controls(live)
                }
            }
        }
    }

    private func controls(_ live: LiveAdjust) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.trf("Trabajo %s: potencia %s %%, velocidad %s %%", live.job, live.powerPct.map(String.init) ?? "-", live.speedPct.map(String.init) ?? "-")).font(.caption).foregroundColor(Forge.text)
            TextField(model.trf("Potencia (%s)", range(live.power, max: LiveAdjust.phonePowerMax)), text: $power).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                .onChange(of: power) { _ in problem = "" }
            TextField(model.trf("Velocidad (%s)", range(live.speed, min: LiveAdjust.phoneSpeedMin)), text: $speed).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                .onChange(of: speed) { _ in problem = "" }
            Text(model.tr("Desde el móvil solo se baja la potencia o se sube la velocidad: un cabezal más lento o más potencia quema más y se ajusta en Studio.")).font(.caption).foregroundColor(Forge.dim)
            if !problem.isEmpty { Text(problem).font(.caption).foregroundColor(Forge.danger) }
            Button {
                switch checkAdjust(power: power, speed: speed, live: live) {
                case .empty: problem = model.tr("Escribe una potencia o una velocidad.")
                case .refused(_, let why): problem = word(why)
                case .ready(let body): problem = ""; model.laserAdjust(w, body)
                }
            } label: { Text(model.tr("Ajustar el trabajo")).frame(maxWidth: .infinity) }
                .buttonStyle(.bordered).disabled(!model.canOrder)
        }
    }

    private func range(_ bound: AdjustBound?, min: Int = 0, max: Int = Int.max) -> String {
        guard let bound else { return "-" }
        return "\(Swift.max(bound.min, min))-\(Swift.min(bound.max, max)) %"
    }

    private func word(_ problem: String) -> String {
        switch problem {
        case "not_whole": return model.tr("Usa un número entero de porcentaje.")
        case "below": return model.tr("Es menos que el valor mínimo que admite el teléfono o el servidor.")
        case "above": return model.tr("Es más que el valor máximo que admite el teléfono o el servidor.")
        default: return model.tr("El servidor no ha dado límites para este valor.")
        }
    }
}
