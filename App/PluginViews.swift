// =============================================================================
// EH3D-IOS-CONTROL - App/PluginViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the machines of the plugins of the server (laser, pick-and-place, board station, CNC, Gerber, CAM, 3D printer, vision, CAD) and the switches of the server: what each machine says of itself,
// a badge when it has only run against a simulator, the interlocks in red, the emergency stop with one touch and no question, the release of a latch (administrators, asked twice), the queue of its jobs
// (the phone shows and cancels them; it never authorizes or starts one) and the limits of temperature of a printer. The rules are in Sources/Eh3dCore/WorkSafety.swift; the Android app and EH3D-STUDIO show the same.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import UniformTypeIdentifiers
import Eh3dCore

/// The word of an interlock that holds a machine.
func interlockWord(_ interlock: Interlock, _ tr: (String) -> String) -> String {
    switch interlock {
    case .latched: return tr("Enclavada")
    case .estopLatched: return tr("Parada de emergencia enclavada")
    case .alarm: return tr("Alarma")
    }
}

/// The word of the state of a job of the queue, with how far it is when it runs.
func workJobWord(_ job: WorkJob, _ tr: (String) -> String) -> String {
    switch job.state {
    case "running": return tr("En marcha") + " · \(job.percent) %"
    case "paused": return tr("En pausa")
    case "stopping": return tr("Parando")
    default: return tr("En cola")
    }
}

/// What a switch of the server does when it is on; all four are off by default.
func switchNote(_ key: String, _ tr: (String) -> String) -> String {
    switch key {
    case "mdns_announce": return tr("Apagado por defecto. Encendido: el servidor se anuncia en la red local.")
    case "compat_api": return tr("Apagado por defecto. Encendido: las rutas de Moonraker y OctoPrint responden lecturas en la raíz de la dirección.")
    case "compat_write": return tr("Apagado por defecto. Encendido: esas rutas también pueden escribir (pausar, cancelar, subir un archivo a la cola). Nada arranca solo.")
    case "slice_enabled": return tr("Apagado por defecto. Encendido: el servidor puede laminar mallas a G-code.")
    default: return ""
    }
}

/// The word of the kind of a node of a pick-and-place machine.
func pnpKindWord(_ kind: String, _ tr: (String) -> String) -> String { kind == "head" ? tr("Cabezal") : tr("Alimentador") }

/// A node of a pick-and-place machine: its kind, address and machine, whether the server counts it ready (green) or not (red; a node that is switched off is grey), its health as the server says it,
/// the last error of its poll and the numbers it said last. The token is never shown (the phone never reads it). The nodes are registered and changed in EH3D-STUDIO.
struct PnpNodeCard: View {
    @ObservedObject var model: AppModel
    let n: PnpNode

    var body: some View {
        let color = !n.enabled ? Forge.dim : n.ready ? Forge.green : Forge.danger
        let place = n.machine.isEmpty ? n.address : n.address + " · " + n.machine
        let kind = pnpKindWord(n.kind, model.tr)
        let health = n.lastError.isEmpty ? "health: " + n.health : "health: " + n.health + " · " + n.lastError
        Card(accent: color) {
            HStack(spacing: 10) {
                Light(color: color, live: n.ready)
                VStack(alignment: .leading) {
                    Text(n.name).font(.headline).foregroundColor(Forge.text)
                    Text(kind + " · " + place).font(.caption).foregroundColor(Forge.dim)
                }
                Spacer()
                Pill(text: n.ready ? model.tr("Listo") : model.tr("No listo"), color: color)
            }
            if n.simulatorOnly { Pill(text: model.tr("SOLO SIMULADOR"), color: Forge.orange) }
            Text(health).font(.caption).foregroundColor(Forge.text)
            if let slow = n.slow {
                Text(model.trf("Consultado demasiado despacio: el servidor lo consulta cada %d s y pasa a su estado seguro tras %d ms sin consultas.", slow.pollS, slow.linkLostMs)).font(.caption).foregroundColor(Forge.danger)
                if !slow.declared { Text(model.tr("El nodo no ha dicho su tiempo: se usa el valor por defecto de su contrato.")).font(.caption).foregroundColor(Forge.dim) }
                Text(model.tr("Baje pnp_node_poll_s en server.cfg (1 por defecto) y reinicie el servidor. Un nodo ajustado a menos de 1000 ms no se puede mantener atendido con este ajuste.")).font(.caption).foregroundColor(Forge.dim)
            }
            ForEach(Array(n.facts.enumerated()), id: \.offset) { _, line in
                Text("\(line.key): \(line.value)").font(.caption).foregroundColor(Forge.dim)
            }
            HeadParkedBlock(model: model, n: n)
            HeadOutputsBlock(model: model, n: n)
        }
    }
}

extension NodeVersion {
    var listKey: String { kind + "-" + id }
}

/// The firmware version of one node, the one the server expects and how they compare. Read only: a node is updated at its own panel.
struct NodeVersionCard: View {
    @ObservedObject var model: AppModel
    let n: NodeVersion

    var body: some View {
        let color: Color
        let state: String
        switch n.state {
        case "current": color = Forge.green; state = model.tr("la esperada")
        case "behind": color = Forge.danger; state = model.tr("antigua")
        case "unchecked": color = Forge.dim; state = model.tr("sin juzgar")
        case "ahead": color = Forge.dim; state = model.tr("más nueva que la esperada")
        default: color = Forge.orange; state = model.tr("no se puede leer")
        }
        let kind = n.kind == "feeder" ? model.tr("Nodo de alimentadores") : n.kind == "head" ? model.tr("Nodo de cabezal") : model.tr("Nodo del cabezal de taladrado")
        let unknown = model.tr("desconocida")
        return Card(accent: color) {
            HStack(spacing: 10) {
                VStack(alignment: .leading) {
                    Text(n.name).font(.headline).foregroundColor(Forge.text)
                    Text(kind).font(.caption).foregroundColor(Forge.dim)
                }
                Spacer()
                Pill(text: state, color: color)
            }
            Text(model.trf("Versión %s, esperada %s", n.version ?? unknown, n.expected ?? unknown)).font(.caption).foregroundColor(Forge.text)
            if n.notice { Text(model.tr("Revisa este nodo")).font(.caption).foregroundColor(Forge.orange) }
        }
    }
}

/// What a button of the card asks a second time before it does anything.
private enum Pending: Equatable {
    case release
    case cancel(WorkJob)
    case heaterOff(String)
}

/// The warnings of the travel check and of the loosened rules of a job.
@ViewBuilder
func checkLines(_ check: WorkCheck?, _ tr: (String) -> String) -> some View {
    if let check {
        ForEach(WorkChecks.lines(check, tr), id: \.self) { Text($0).font(.caption).foregroundColor(Forge.orange) }
    }
}

/// The badge of the authorization of a job: green when the present hash is authorized, red when the authorization is for another hash, orange when nobody has authorized it.
func authBadge(_ auth: JobAuth, _ tr: (String) -> String) -> Pill {
    switch auth {
    case .authorized: return Pill(text: tr("Autorizado"), color: Forge.green)
    case .stale: return Pill(text: tr("Caducado"), color: Forge.danger)
    case .none: return Pill(text: tr("Sin autorizar"), color: Forge.orange)
    }
}

/// A machine of a plugin of the server: its state, the badge of the simulator, its interlocks in red, what the plugin says of it, the emergency stop (an operator: one touch, no question), the release of a
/// latch (an administrator: asked twice) and the jobs of its queue (an operator cancels one; they are started in Studio or on the panel of the machine).
struct WorkMachineCard: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var pending: Pending?
    @State private var pickingFile = false

    var body: some View {
        let busy = w.state == "busy"
        let color = w.latched ? Forge.danger : busy ? Forge.amber : Forge.green
        let word = w.latched ? model.tr("Bloqueada") : busy ? model.tr("Trabajando") : model.tr("Libre")
        let queue = MachineSafety.activeJobs(model.workJobs, machineId: w.id)
        Card(accent: color) {
            HStack(spacing: 10) {
                Light(color: color, live: busy && !w.latched)
                VStack(alignment: .leading) {
                    Text(w.name).font(.headline).foregroundColor(Forge.text)
                    Text(w.plugin).font(.caption).foregroundColor(Forge.dim)
                }
                Spacer()
                Pill(text: word, color: color)
            }
            if w.simulatorOnly {
                Pill(text: model.tr("SOLO SIMULADOR"), color: Forge.orange)
                Text(model.tr("Esta máquina solo ha funcionado contra un simulador: aún no hay prueba en una máquina real.")).font(.caption).foregroundColor(Forge.dim)
            }
            ForEach(Array(w.interlocks.enumerated()), id: \.offset) { _, interlock in Pill(text: interlockWord(interlock, model.tr), color: Forge.danger) }
            if w.autoStart { Pill(text: model.tr("Arranca los trabajos sola"), color: Forge.danger) }
            if let limits = w.limits {
                Text(model.trf("Límites de temperatura (°C): boquilla %s · cama %s · cámara %s", MachineSafety.limitText(limits.hotendC), MachineSafety.limitText(limits.bedC), MachineSafety.limitText(limits.chamberC)))
                    .font(.caption).foregroundColor(Forge.text)
            }
            if !w.heaters.isEmpty {
                Text(model.trf("Temperaturas (°C): %s", w.heaters.map { MachineSafety.heaterText($0) }.joined(separator: " · "))).font(.caption).foregroundColor(Forge.dim)
            }
            ForEach(MachineSafety.heatersToSwitchOff(isOperator: model.canOperate, w), id: \.self) { heater in
                // with nothing running it goes at once; in the middle of a print it is asked once, because the print is lost
                Button { if busy { pending = .heaterOff(heater) } else { model.heaterOff(w, heater: heater) } } label: { Text(model.trf("Apagar calentador %s", heater)).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            }
            ForEach(Array(MachineSafety.facts(w).enumerated()), id: \.offset) { _, line in
                Text("\(line.key): \(line.value)").font(.caption).foregroundColor(Forge.dim)
            }
            if MachineSafety.stopOnlyWithAll(isOperator: model.canOperate, w) {
                Text(model.tr("Su usuario no puede cancelar el trabajo de esta máquina: use PARAR TODAS LAS MÁQUINAS.")).font(.caption).foregroundColor(Forge.orange)
            }
            if MachineSafety.canStop(isOperator: model.canOperate, w) {
                Button { model.emergencyStopWork(w) } label: { Text(model.tr("PARADA DE EMERGENCIA")).font(.headline).frame(maxWidth: .infinity).frame(height: 44) }
                    .prominent(danger: true).tint(Forge.danger)
            }
            if MachineSafety.canRelease(isAdmin: model.canAdmin, w) {
                Button { pending = .release } label: { Text(model.tr("Soltar el enclavamiento")).frame(maxWidth: .infinity) }.buttonStyle(.bordered).disabled(!model.canOrder)
            } else if !w.interlocks.isEmpty && !model.canAdmin {
                Text(model.tr("Solo un administrador puede soltar el enclavamiento de una máquina.")).font(.caption).foregroundColor(Forge.dim)
            }
            if w.plugin == "bambu" {
                BambuStateBlock(model: model, w: w)
                BambuOrdersBlock(model: model, w: w)
                BambuCertificateBlock(model: model, w: w)
                PrinterFilesBlock(model: model, w: w)
            }
            // where a CNC machine is, read only and only when the person asks
            if w.plugin == "cnc" { CncPositionBlock(model: model, w: w) }
            // moving a CNC machine by hand or a test fire of a laser: confirmed apart, then only while a finger holds the button
            HoldBlock(model: model, w: w)
            // the adjustment of a laser job that runs, only while the server has it on and a job is active
            // the percents typed for one job are never left for the next one
            if w.plugin == "laser" { LaserAdjustBlock(model: model, w: w).id(w.liveAdjust?.job ?? "") }
            // the settings of single objects of a laser job: an operator only; the server only checks the changes
            if w.plugin == "laser" && model.canOperate {
                Button { model.openLaserObjects(w.id) } label: { Text(model.lo("lo_title")).frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            }
            // a file of the phone for a 3D printer; not for a machine that starts its queue by itself
            if w.plugin == "printer3d" && model.canOperate && !w.autoStart {
                Button { pickingFile = true } label: { Text(model.tr("Enviar un archivo G-code")).frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).disabled(!model.canOrder)
                    .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                        if case .success(let urls) = result, let url = urls.first { model.sendPrintFile(w.id, url) }
                    }
                Text(model.tr("El servidor comprueba el archivo y lo deja retenido. Desde el móvil no se puede iniciar.")).font(.caption).foregroundColor(Forge.dim)
            }
            // a program file for a CNC or laser machine, only while the server offers it: it stays held and no phone starts it
            if MachineSafety.canSendFile(isOperator: model.canOperate, w) {
                Button { pickingFile = true } label: { Text(model.tr("Enviar un archivo G-code")).frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).disabled(!model.canOrder)
                    .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                        if case .success(let urls) = result, let url = urls.first { model.sendMachineFile(w.id, url) }
                    }
                Text(model.tr("El servidor comprueba el archivo y lo deja retenido. Desde el móvil no se puede iniciar.")).font(.caption).foregroundColor(Forge.dim)
            }
            if !queue.isEmpty {
                Title(model.tr("Trabajos en la cola"))
                // no phone sets a machine going, whatever its plugin: there is no button to start or authorize a job
                Text(model.tr("Desde el móvil no se puede iniciar. El trabajo queda retenido hasta que se inicie en Studio o en el panel de la máquina.")).font(.caption).foregroundColor(Forge.dim)
                ForEach(Array(queue.prefix(5)), id: \.id) { job in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(job.name.isEmpty ? job.id : job.name).foregroundColor(Forge.text)
                            Text(workJobWord(job, model.tr)).font(.caption).foregroundColor(Forge.dim)
                            checkLines(model.workChecks[job.id], model.tr)
                            if job.fromPhone { Text(model.tr("Enviado desde un móvil: solo se inicia en Studio o en el panel de la máquina.")).font(.caption).foregroundColor(Forge.orange) }
                            if !job.toolpathSha256.isEmpty {
                                Text(model.trf("Código del trabajo: %s", MachineSafety.shortHash(job.toolpathSha256))).font(.caption).foregroundColor(Forge.dim)
                                authBadge(MachineSafety.authOf(job), model.tr)
                            }
                        }
                        Spacer()
                        if MachineSafety.canCancelJob(isOperator: model.canOperate, job) { Button(model.tr("Cancelar")) { pending = .cancel(job) } }
                    }
                }
            }
            // the last finished check of a board stays on the card while it has something to warn of
            if let job = WorkChecks.lastCheck(model.workJobs, machineId: w.id), let check = model.workChecks[job.id], check.warns {
                Text(model.trf("Última comprobación: %s", job.name.isEmpty ? job.id : job.name)).font(.caption).foregroundColor(Forge.text)
                checkLines(check, model.tr)
            }
        }
        .confirmationDialog(askTitle(pending), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending) { ask in
            switch ask {
            case .heaterOff(let heater):
                Button(model.tr("APAGAR"), role: .destructive) { model.heaterOff(w, heater: heater) }
                Button(model.tr("No apagar"), role: .cancel) {}
            case .release:
                Button(model.tr("SOLTAR"), role: .destructive) { model.releaseWork(w) }
                Button(model.tr("No soltar"), role: .cancel) {}
            case .cancel(let job):
                Button(model.tr("Cancelar"), role: .destructive) { model.cancelWorkJob(job.id) }
                Button(model.tr("No cancelar"), role: .cancel) {}
            }
        } message: { ask in
            Text(askText(ask))
        }
    }

    private func askTitle(_ ask: Pending?) -> String {
        switch ask {
        case .release: return model.tr("Soltar el enclavamiento")
        case .cancel: return model.tr("Cancelar")
        case .heaterOff(let heater): return model.trf("Apagar calentador %s", heater)
        case nil: return ""
        }
    }

    private func askText(_ ask: Pending) -> String {
        switch ask {
        case .release: return model.tr("¿Soltar el enclavamiento de esta máquina? Compruebe antes que es seguro volver a trabajar.")
        case .cancel(let job): return model.tr("¿Cancelar este trabajo?") + "\n\n" + (job.name.isEmpty ? job.id : job.name)
        case .heaterOff: return model.tr("¿Apagar este calentador? La máquina está trabajando y la impresión puede estropearse.")
        }
    }
}

/// The switches of security of the server that the app explains, for an administrator: whether each is on and what it does. They are changed in EH3D-STUDIO.
struct ServerSwitchesCard: View {
    @ObservedObject var model: AppModel
    var body: some View {
        Card {
            Title(model.tr("Interruptores del servidor"))
            ForEach(model.switches, id: \.key) { item in
                HStack {
                    Text(item.key).foregroundColor(Forge.text)
                    Spacer()
                    Pill(text: item.on ? model.tr("Encendido") : model.tr("Apagado"), color: item.safe ? Forge.green : Forge.orange)
                }
                Text(switchNote(item.key, model.tr)).font(.caption).foregroundColor(Forge.dim)
            }
            Text(model.tr("Se cambian en EH3D-STUDIO. Los cuatro vienen apagados por defecto.")).font(.caption).foregroundColor(Forge.dim)
        }
    }
}
