// =============================================================================
// EH3D-IOS-CONTROL - App/RecordsViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the pages of the revisions of the projects and of the records of the server, and the blocks of the outputs of a head node (switching off only) and of the files of a Bambu Lab printer.
import SwiftUI
import Eh3dCore

/// A withdrawal or a restore that waits for the second touch.
private struct RevisionAsk {
    let number: Int
    let withdraw: Bool
}

struct RevisionsView: View {
    @ObservedObject var model: AppModel
    @State private var asked: RevisionAsk?

    var body: some View {
        let state = model.revisions
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Revisiones de proyectos")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(model.tr("Retirar una revisión no borra su archivo y se puede restaurar. Solo su propietario o un administrador.")).font(.caption).foregroundColor(Forge.dim)
                if state.loading { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                if let failure = state.error { Text(failure).foregroundColor(Forge.orange) }
                if let projects = state.projects {
                    if projects.isEmpty { Text(model.tr("No hay proyectos en el servidor.")).foregroundColor(Forge.dim) }
                    ForEach(projects, id: \.id) { p in
                        Button(state.open?.id == p.id ? "• " + p.name : p.name) { model.revisionsOpen(p.id) }.buttonStyle(.bordered)
                    }
                }
                if let project = state.open {
                    Toggle(model.trf("Mostrar las retiradas (%d)", project.withdrawnCount), isOn: Binding(get: { model.revisions.showWithdrawn }, set: { model.revisionsShowWithdrawn($0) })).foregroundColor(Forge.text)
                    ForEach(project.revisions, id: \.number) { revision in card(project, revision) }
                }
            }
            .padding(16)
        }
        .onAppear { model.revisionsList() }
        .confirmationDialog(model.tr("Revisiones de proyectos"), isPresented: Binding(get: { asked != nil }, set: { if !$0 { asked = nil } }), titleVisibility: .visible, presenting: asked) { ask in
            Button(model.tr("ENVIAR")) { model.revisionChange(ask.number, withdraw: ask.withdraw) }
            Button(model.tr("No enviar"), role: .cancel) {}
        } message: { ask in
            Text(ask.withdraw ? model.trf("¿Retirar la revisión %d? Nada nuevo se podrá hacer con su archivo hasta restaurarla.", ask.number) : model.trf("¿Restaurar la revisión %d?", ask.number))
        }
    }

    private func card(_ project: SharedProject, _ revision: Revision) -> some View {
        let gone = revision.withdrawnBy != nil
        let date = DateFormatter.localizedString(from: Date(timeIntervalSince1970: TimeInterval(revision.at)), dateStyle: .short, timeStyle: .short)
        return Card(accent: gone ? Forge.dim : (revision.number == project.head ? Forge.green : Forge.amber)) {
            Title(model.trf("Revisión %d", revision.number))
            Text(revision.by + " · " + date).font(.caption).foregroundColor(Forge.dim)
            if let by = revision.withdrawnBy { Text(model.trf("Retirada por %s", by)).font(.caption).foregroundColor(Forge.orange) }
            if mayWithdraw(project, user: model.login?.name ?? "", operator: model.canOperate, admin: model.canAdmin) {
                Button(gone ? model.tr("Restaurar") : model.tr("Retirar")) { asked = RevisionAsk(number: revision.number, withdraw: !gone) }
                    .buttonStyle(.bordered).disabled(model.revisions.loading)
            }
        }
    }
}

struct ServerRecordsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let state = model.records
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Procesos y pruebas de material")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(model.tr("Solo lectura: se cambian en EH3D-STUDIO y en los programas.")).font(.caption).foregroundColor(Forge.dim)
                if state.loading { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                if let failure = state.error { Text(failure).foregroundColor(Forge.orange) }
                if let list = state.processes {
                    Title(model.tr("Procesos de placas pick-and-place"))
                    if list.isEmpty { Text(model.tr("No hay ninguno guardado.")).foregroundColor(Forge.dim) }
                    ForEach(list, id: \.id) { process in processCard(process) }
                }
                if let list = state.tests {
                    Title(model.tr("Pruebas de material del láser"))
                    if list.isEmpty { Text(model.tr("No hay ninguno guardado.")).foregroundColor(Forge.dim) }
                    ForEach(list, id: \.id) { t in testCard(t) }
                }
            }
            .padding(16)
        }
        .onAppear { model.recordsLoad() }
    }

    private func processCard(_ process: BoardProcess) -> some View {
        Card(accent: Forge.amber) {
            Title(process.name)
            if !process.job.isEmpty { Text(process.job).font(.caption).foregroundColor(Forge.dim) }
            ForEach(Array(process.phases.enumerated()), id: \.offset) { _, phase in
                Text(phase.name + " · " + phaseWord(phase.state) + " · " + phase.tasks.joined(separator: ", ")).font(.caption).foregroundColor(phase.state == "going" ? Forge.amber : Forge.text)
            }
        }
    }

    private func phaseWord(_ state: String) -> String {
        switch state {
        case "done": return model.tr("hecha")
        case "going": return model.tr("en curso")
        case "pending": return model.tr("pendiente")
        default: return state
        }
    }

    private func testCard(_ t: MaterialTest) -> some View {
        let plain = { (v: Double) -> String in v == v.rounded() && abs(v) < 1e15 ? String(Int(v)) : String(v) }
        var parts: [String] = []
        if let v = t.powerPct { parts.append(plain(v) + " %") }
        if let v = t.speedMmMin { parts.append(plain(v) + " mm/min") }
        if let v = t.passes { parts.append(model.trf("Pasadas: %d", v)) }
        if let v = t.intervalMm { parts.append(model.trf("Intervalo: %s mm", plain(v))) }
        if let v = t.kerfMm { parts.append("kerf " + plain(v) + " mm") }
        let title = t.material + (t.thicknessMm.map { " · " + plain($0) + " mm" } ?? "")
        return Card(accent: Forge.amber) {
            Title(title)
            Text(parts.joined(separator: " · ")).font(.caption).foregroundColor(Forge.text)
            Text([t.kind, t.machine, t.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundColor(Forge.dim)
        }
    }
}

/// The dispenser and the actuators of a head node. The phone only stops and switches off: the buttons are there even when the state cannot be read, and no button switches anything on.
struct HeadOutputsBlock: View {
    @ObservedObject var model: AppModel
    let n: PnpNode

    var body: some View {
        if n.kind == "head" && n.enabled {
            if let state = model.headOutputs[n.id] {
                Text(model.tr("Este teléfono solo apaga y para: para encender, use EH3D-STUDIO o un panel.")).font(.caption).foregroundColor(Forge.dim)
                if let failure = state.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
                if let outputs = state.outputs {
                    Text(model.trf("Dosificador: %s", outputs.dispenserConfigured ? outputs.dispenserPhase : model.tr("sin configurar"))).font(.caption).foregroundColor(Forge.text)
                    ForEach(outputs.actuators.filter { $0.configured }, id: \.id) { a in
                        Text(model.trf("Actuador %d: %d %%", a.id, a.percent)).font(.caption).foregroundColor(a.percent > 0 ? Forge.orange : Forge.text)
                    }
                }
                Button(model.tr("Parar el dosificador")) { model.headDispenserStop(n.id) }.buttonStyle(.bordered)
                HStack {
                    ForEach(1...headActuators, id: \.self) { number in
                        Button(model.trf("Apagar %d", number)) { model.headActuatorOff(n.id, number) }.buttonStyle(.bordered)
                    }
                }
                Button(model.tr("Leer otra vez")) { model.headRead(n.id) }.buttonStyle(.bordered).disabled(state.loading)
            } else {
                Button(model.tr("Dosificador y actuadores")) { model.headRead(n.id) }.buttonStyle(.bordered)
            }
        }
    }
}

/// The `.3mf` files of a Bambu Lab printer read over the network: list and save a copy on the phone. Nothing is uploaded, deleted or printed.
struct PrinterFilesBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var moving = false

    var body: some View {
        if w.plugin == "bambu" && model.canOperate && w.detail.contains(where: { $0.key == "source" && $0.value == "network" }) {
            let state = model.printerFiles[w.id]
            VStack(alignment: .leading, spacing: 6) {
                Button(model.tr("Archivos de la impresora")) { model.printerFilesList(w.id) }.buttonStyle(.bordered).disabled(state?.loading == true)
                if let failure = state?.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
                if state?.loading == true { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                if let list = state?.files {
                    if list.files.isEmpty { Text(model.tr("La impresora no tiene archivos .3mf.")).font(.caption).foregroundColor(Forge.dim) }
                    ForEach(list.files, id: \.name) { file in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(file.name).font(.caption).foregroundColor(Forge.text)
                                Text(model.trf("%d KB", file.bytes / 1024)).font(.caption).foregroundColor(Forge.dim)
                            }
                            Spacer()
                            Button(model.tr("Guardar")) { model.printerFileSave(w.id, file) }.buttonStyle(.bordered)
                        }
                    }
                }
            }
            .onChange(of: model.printerDownload?.machine) { machine in moving = machine == w.id }
            .fileMover(isPresented: $moving, file: model.printerDownload?.url) { result in
                model.printerFileMoved(saved: (try? result.get()) != nil)
            }
        }
    }
}
