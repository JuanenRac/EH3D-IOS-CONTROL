// =============================================================================
// EH3D-IOS-CONTROL - App/AutomationViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the page of the scheduled jobs (list and take away) and the block of the state of a Bambu Lab printer, read only.
import SwiftUI
import Eh3dCore

struct SchedulesView: View {
    @ObservedObject var model: AppModel
    @State private var asked: ScheduledJob?

    var body: some View {
        let state = model.schedules
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Trabajos programados")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(model.tr("A su hora, el servidor solo pone el trabajo en la cola, retenido: nada se inicia. Se programan en EH3D-STUDIO.")).font(.caption).foregroundColor(Forge.dim)
                if state.loading { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                if let failure = state.error { Text(failure).foregroundColor(Forge.orange) }
                if let list = state.list {
                    if !list.enabled { Text(model.tr("Los trabajos programados están apagados en el servidor.")).foregroundColor(Forge.orange) }
                    if list.items.isEmpty { Text(model.tr("No hay ninguno guardado.")).foregroundColor(Forge.dim) }
                    ForEach(list.items, id: \.id) { item in card(item) }
                }
                Button(model.tr("Leer otra vez")) { model.schedulesLoad() }.buttonStyle(.bordered).disabled(state.loading)
            }
            .padding(16)
        }
        .onAppear { model.schedulesLoad() }
        .confirmationDialog(model.tr("Trabajos programados"), isPresented: Binding(get: { asked != nil }, set: { if !$0 { asked = nil } }), titleVisibility: .visible, presenting: asked) { item in
            Button(model.tr("Quitar"), role: .destructive) { model.scheduleRemove(item.id) }
            Button(model.tr("Cancelar"), role: .cancel) {}
        } message: { item in
            Text(model.trf("¿Quitar «%s»? Un trabajo que ya se puso en la cola se queda allí.", item.name.isEmpty ? item.id : item.name))
        }
    }

    private func card(_ item: ScheduledJob) -> some View {
        let date = DateFormatter.localizedString(from: Date(timeIntervalSince1970: TimeInterval(item.atS)), dateStyle: .medium, timeStyle: .short)
        return Card(accent: item.state == "missed" || item.state == "failed" ? Forge.orange : Forge.amber) {
            Title(item.name.isEmpty ? item.id : item.name)
            Text(date).foregroundColor(Forge.text)
            Text([item.machine, item.by].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundColor(Forge.dim)
            Text(model.tr(scheduleStateSentence(item.state))).font(.caption).foregroundColor(Forge.text)
            if !item.reason.isEmpty { Text(why(item.reason)).font(.caption).foregroundColor(Forge.orange) }
            if mayRemoveSchedule(operator: model.canOperate, item) {
                Button(model.tr("Quitar")) { asked = item }.buttonStyle(.bordered).disabled(model.schedules.loading)
            }
        }
    }

    private func why(_ reason: String) -> String {
        if let key = scheduleReasonSentence(reason) { return model.tr(key) }
        return ServerErrors.text(reason, language: model.language) ?? reason
    }
}

/// The state of a `bambu` machine, asked only when the person presses the button.
struct BambuStateBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine

    var body: some View {
        let state = model.bambuStates[w.id]
        VStack(alignment: .leading, spacing: 4) {
            Button(state?.reading == nil ? model.tr("Estado de la impresora") : model.tr("Leer otra vez")) { model.bambuStateRead(w.id) }
                .buttonStyle(.bordered).disabled(state?.loading == true)
            if let failure = state?.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
            if state?.loading == true { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
            if let reading = state?.reading { lines(reading) }
        }
    }

    @ViewBuilder
    private func lines(_ r: BambuReading) -> some View {
        switch r.evidence {
        case "simulator": Pill(text: model.tr("SOLO SIMULADOR"), color: Forge.orange)
        case "capture": Pill(text: model.tr("Leído de una grabación"), color: Forge.orange)
        default: Pill(text: model.tr("Sin validar en hardware"), color: Forge.dim)
        }
        if let key = bambuHealthSentence(r.health, r.linkError) { Text(model.tr(key)).font(.caption).foregroundColor(Forge.orange) }
        ForEach(Array(texts(r).enumerated()), id: \.offset) { entry in
            Text(entry.element).font(.caption).foregroundColor(Forge.text)
        }
    }

    private func texts(_ r: BambuReading) -> [String] {
        let unknown = model.tr("desconocido")
        var out: [String] = []
        if !r.fresh, let age = r.ageS { out.append(model.trf("dicho hace %d s", age)) }
        out.append(model.trf("Estado: %s", stateWord(r.state)))
        if !r.jobName.isEmpty { out.append(r.jobName) }
        out.append(model.trf("Progreso: %s", printerPercent(r.progressPct, unknown: unknown)))
        if let left = r.remainingS {
            let time = printerTimeLeft(left)
            out.append(model.trf("Tiempo restante: %s", time.hours > 0 ? model.trf("%d h %d min", time.hours, time.minutes) : model.trf("%d min", time.minutes)))
        }
        out.append(model.trf("Capa: %s de %s", printerNumber(r.layer, unknown: unknown), printerNumber(r.layers, unknown: unknown)))
        for t in r.temperatures {
            let name = t.name == "nozzle" ? model.tr("Boquilla") : (t.name == "bed" ? model.tr("Cama") : model.tr("Cámara cerrada"))
            out.append(model.trf("%s: %s (objetivo %s)", name, printerDegrees(t.currentC, unknown: unknown), printerDegrees(t.targetC, unknown: unknown)))
        }
        out.append(model.trf("Ventiladores: pieza %s · auxiliar %s · cámara %s", printerPercent(r.fanPartPct, unknown: unknown), printerPercent(r.fanAuxPct, unknown: unknown), printerPercent(r.fanChamberPct, unknown: unknown)))
        if let nozzle = r.nozzleMm { out.append(model.trf("Boquilla de %s mm", String(nozzle))) }
        if let wifi = r.wifiDbm { out.append("Wi-Fi \(Int(wifi)) dBm") }
        for t in r.trays {
            let tray = model.trf("AMS %d, bandeja %d: %s · queda %s", t.unit + 1, t.slot + 1, t.material.isEmpty ? unknown : t.material, printerPercent(t.remainPct, unknown: unknown))
            out.append(t.active ? "• " + tray : tray)
        }
        if r.alerts.isEmpty { out.append(model.tr("Sin alertas")) }
        for a in r.alerts {
            let word = a.severity == "error" ? model.tr("Error") : (a.severity == "info" ? model.tr("Información") : model.tr("Aviso"))
            out.append("\(word): \(a.code)")
        }
        return out
    }

    private func stateWord(_ state: String) -> String {
        switch state {
        case "idle": return model.tr("En reposo")
        case "preparing": return model.tr("Preparando")
        case "printing": return model.tr("Imprimiendo")
        case "paused": return model.tr("En pausa")
        case "finished": return model.tr("Terminada")
        case "failed": return model.tr("Fallida")
        case "cancelled": return model.tr("Cancelada")
        case "error": return model.tr("Error")
        case "emergency": return model.tr("Firmware parado")
        default: return model.tr("desconocido")
        }
    }
}
