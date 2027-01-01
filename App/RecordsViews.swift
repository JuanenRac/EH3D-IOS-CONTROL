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

/// A head that moves no nozzle until a person says that they are parked: the button is there only while the node says so. The person is asked to look at the head, and
/// types the password again; nothing sends it by itself.
struct HeadParkedBlock: View {
    @ObservedObject var model: AppModel
    let n: PnpNode
    @State private var asked = false
    /// Typed again for this one order; forgotten with the question.
    @State private var password = ""

    private func forget() {
        asked = false
        password = ""
    }

    var body: some View {
        if n.kind == "head" && n.enabled && n.needsParked {
            Text(model.tr("El cabezal no mueve ninguna boquilla hasta que una persona confirme que están aparcadas.")).font(.caption).foregroundColor(Forge.orange)
            Button(model.tr("Boquillas aparcadas")) { password = ""; asked = true }.buttonStyle(.bordered).disabled(!model.canOrder || model.parkedSending.contains(n.id))
            if asked {
                Text(model.tr("Mire el cabezal antes de confirmar: todas las boquillas arriba y todos los giros a cero. El servidor no puede comprobarlo.")).font(.caption).foregroundColor(Forge.danger)
                SecureField(model.tr("Contraseña"), text: $password).textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true)
                HStack {
                    Button(model.tr("CONFIRMAR")) {
                        let typed = password
                        if typed.isEmpty { return }
                        forget()
                        model.withPhoneLock { model.headParked(n.id, password: typed) }
                    }.buttonStyle(.borderedProminent).tint(Forge.danger)
                    Button(model.tr("Cancelar")) { forget() }.buttonStyle(.bordered)
                }
                .onDisappear { forget() }
            }
        }
    }
}

/// The dispenser, the actuators and the check of a head node. Stopping and switching off are sent at once, and their buttons are there even when the state cannot be read.
/// Switching on and the check are asked first, with the password typed again and the lock of the phone; the server takes them only while it allows phones to.
struct HeadOutputsBlock: View {
    @ObservedObject var model: AppModel
    let n: PnpNode
    /// The order of switching on that waits for the yes of the person; the password and the power are forgotten with the question.
    @State private var asked: HeadOn?
    @State private var password = ""
    @State private var percent = ""

    private func ask(_ order: HeadOn) {
        password = ""
        percent = ""
        asked = order
    }

    private func forget() {
        asked = nil
        password = ""
        percent = ""
    }

    private func question(_ order: HeadOn) -> String {
        switch order {
        case let .actuator(id, _): return model.trf("¿Encender el actuador %d del cabezal? Compruebe que nadie tiene las manos en la máquina y que la ve.", id)
        case .pulse: return model.tr("¿Dosificar un pulso de pasta? Compruebe que nadie tiene las manos en la máquina y que la ve.")
        case .prime: return model.tr("¿Cebar el dosificador? Saldrá pasta. Compruebe que nadie tiene las manos en la máquina y que la ve.")
        case .check: return model.tr("¿Comprobar el cabezal? La comprobación abre las válvulas. Compruebe que nadie tiene las manos en la máquina y que la ve.")
        }
    }

    /// Confirming is offered only when there is something that can be sent: a button that does nothing says nothing.
    private func powerMissing(_ order: HeadOn) -> Bool {
        if case .actuator = order { return !headPowerValid(percent) }
        return false
    }

    private func confirm() {
        guard var order = asked, !password.isEmpty else { return }
        if case let .actuator(id, _) = order {
            guard let power = Int(percent.trimmingCharacters(in: .whitespaces)), (1...100).contains(power) else { return }
            order = .actuator(id: id, percent: power)
        }
        let typed = password
        forget()
        model.withPhoneLock { model.headSwitchOn(n.id, password: typed, order: order) }
    }

    var body: some View {
        if n.kind == "head" && n.enabled {
            if let state = model.headOutputs[n.id] {
                Text(model.tr("Encender pide su contraseña cada vez y que el servidor lo permita; parar y apagar se envían al instante.")).font(.caption).foregroundColor(Forge.dim)
                if let failure = state.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
                if let outputs = state.outputs {
                    Text(model.trf("Dosificador: %s", outputs.dispenserConfigured ? dispenserPhaseText(outputs.dispenserPhase, model.tr) : model.tr("sin configurar"))).font(.caption).foregroundColor(Forge.text)
                    ForEach(outputs.actuators.filter { $0.configured }, id: \.id) { a in
                        Text(model.trf("Actuador %d: %d %%", a.id, a.percent) + timedOutMark(a.timedOut)).font(.caption).foregroundColor(a.percent > 0 || a.timedOut ? Forge.orange : Forge.text)
                    }
                }
                Button(model.tr("Parar el dosificador")) { model.headDispenserStop(n.id) }.buttonStyle(.bordered)
                HStack {
                    ForEach(1...headActuators, id: \.self) { number in
                        Button(model.trf("Apagar %d", number)) { model.headActuatorOff(n.id, number) }.buttonStyle(.bordered)
                    }
                }
                let closed = !model.canOrder || state.loading
                if let outputs = state.outputs {
                    ForEach(outputs.actuators.filter { $0.configured }, id: \.id) { a in
                        Button(model.trf("Encender %d", a.id)) { ask(.actuator(id: a.id, percent: 0)) }.buttonStyle(.bordered).disabled(closed)
                    }
                    if outputs.dispenserConfigured {
                        Button(model.tr("Dosificar un pulso")) { ask(.pulse) }.buttonStyle(.bordered).disabled(closed)
                        Button(model.tr("Cebar el dosificador")) { ask(.prime) }.buttonStyle(.bordered).disabled(closed)
                    }
                }
                Button(model.tr("Comprobar el cabezal")) { ask(.check) }.buttonStyle(.bordered).disabled(closed)
                if let order = asked {
                    Text(question(order)).font(.callout).foregroundColor(Forge.orange)
                    if case .actuator = order {
                        TextField(model.tr("Potencia (1 a 100 %)"), text: $percent).textFieldStyle(.roundedBorder).keyboardType(.numberPad)
                    }
                    SecureField(model.tr("Contraseña"), text: $password).textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true)
                    HStack {
                        Button(model.tr("CONFIRMAR")) { confirm() }.buttonStyle(.borderedProminent).disabled(password.isEmpty || closed || powerMissing(order))
                        Button(model.tr("Cancelar")) { forget() }.buttonStyle(.bordered)
                    }
                }
                if let check = state.check {
                    if check.passed { Text(model.tr("Comprobación del cabezal superada.")).font(.caption).foregroundColor(Forge.green) }
                    else { Text(model.trf("Comprobación del cabezal no superada: %s", check.failed.map { headFailureText($0, model.tr) }.joined(separator: ", "))).font(.caption).foregroundColor(Forge.orange) }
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
                    // files of the printer that the server left out of the list
                    if list.skipped > 0 { Text(skippedMark(list.skipped)).font(.caption).foregroundColor(Forge.orange) }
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
            .onChange(of: model.printerDownload?.url) { _ in moving = model.printerDownload?.machine == w.id }
            .fileMover(isPresented: $moving, file: model.printerDownload?.url) { result in
                model.printerFileMoved(saved: (try? result.get()) != nil)
            }
        }
    }
}
