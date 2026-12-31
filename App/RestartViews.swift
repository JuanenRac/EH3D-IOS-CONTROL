// =============================================================================
// EH3D-IOS-CONTROL - App/RestartViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the warning of a restart of the server that waits for a person, with what it discards and its button.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

struct RestartWaitingCard: View {
    @ObservedObject var model: AppModel
    let waiting: RestartWaiting
    /// The question keeps the view it was asked about: its jobs are the ones sent, and the server refuses when there is another one.
    @State private var asked: RestartWaiting?

    private func jobState(_ state: String) -> String {
        switch state {
        case "running": return model.tr("En marcha")
        case "waiting_operator": return model.tr("Espera al operario")
        case "paused": return model.tr("En pausa")
        case "stopping": return model.tr("Parando")
        case "queued": return model.tr("En cola")
        default: return state
        }
    }

    /// What the restart discards, one line each.
    private func discardLines(_ view: RestartWaiting) -> [String] {
        var lines = [model.tr("Reiniciar detiene:")]
        lines += view.jobs.map { job in "· " + [job.machine, job.name, jobState(job.state)].filter { !$0.isEmpty }.joined(separator: " · ") }
        if !view.jobsKnown { lines.append(model.tr("No se sabe qué trabajos hay: puede haber cualquiera en marcha.")) }
        else if view.jobs.isEmpty { lines.append(model.tr("El servidor no ve ningún trabajo en marcha.")) }
        if view.loginsEnd { lines.append(model.tr("Todos tendrán que iniciar sesión de nuevo.")) }
        lines.append(model.tr("Una impresora 3D sigue con su impresión."))
        lines.append(model.tr("Mire las máquinas antes de confirmar."))
        return lines
    }

    var body: some View {
        Card(accent: Forge.danger) {
            Title(model.tr("Reinicio del servidor pendiente"))
            Text(model.tr("La versión nueva está instalada, pero el servidor no se ha reiniciado: no se ha podido saber si hay un trabajo en marcha.")).foregroundColor(Forge.text)
            Text(waiting.why == "old" ? model.tr("La marca de los trabajos es antigua.") : model.tr("La marca de los trabajos está dañada.")).font(.caption).foregroundColor(Forge.orange)
            if let jobs = waiting.markJobs, let age = waiting.markAgeS {
                Text(model.trf("Lo último que dijo: %d trabajos en marcha, hace %d min.", jobs, age / 60)).font(.caption).foregroundColor(Forge.orange)
            }
            ForEach(Array(discardLines(waiting).enumerated()), id: \.offset) { _, line in Text(line).font(.caption).foregroundColor(Forge.dim) }
            Button(model.tr("Reiniciar el servidor")) { asked = waiting }.buttonStyle(.bordered).tint(Forge.danger).disabled(!model.canOrder)
        }
        .confirmationDialog(model.tr("Reiniciar el servidor"), isPresented: Binding(get: { asked != nil }, set: { if !$0 { asked = nil } }), titleVisibility: .visible, presenting: asked) { shown in
            Button(model.tr("REINICIAR"), role: .destructive) { model.withPhoneLock { model.confirmRestart(shown) } }
            Button(model.tr("No reiniciar"), role: .cancel) {}
        } message: { shown in Text(discardLines(shown).joined(separator: "\n")) }
    }
}
