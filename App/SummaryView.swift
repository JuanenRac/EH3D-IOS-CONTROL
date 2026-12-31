// =============================================================================
// EH3D-IOS-CONTROL - App/SummaryView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the texts and the sheet of the summary shown before a job starts, and the banner that says how the link to the server is and what became of a stop (the same as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

func linkColor(_ state: LinkState) -> Color {
    switch state {
    case .connected: return Forge.green
    case .stale: return Forge.orange
    case .offline, .wrongServer: return Forge.danger
    }
}

extension AppModel {
    /// One warning of the server about the work, in the language of the app.
    func warningText(_ w: WorkWarning) -> String {
        let a = warningArgs(w)
        switch w.code {
        case "tiny": return trf("Todo el trabajo mide solo %s x %s mm: revise la unidad del archivo", a[0], a[1])
        case "too_big": return trf("El trabajo (%s x %s mm) es mayor que la mesa (%s x %s mm)", a[0], a[1], a[2], a[3])
        case "far": return trf("El trabajo empieza a %s mm de la esquina de la mesa: revise el desplazamiento y la unidad", a[0])
        case "scale": return trf("El archivo de la máquina estira el trabajo (escala %s x %s, no 1)", a[0], a[1])
        case "out_of_course": return trf("El plan lleva el eje %s %s mm más allá de su recorrido", a[0], a[1])
        case "cutter_paths_as_sent": return tr("Las trayectorias se usan tal como se enviaron: no se han desplazado el radio de la fresa de la máquina.")
        case "units_supposed": return tr("El archivo no declara cómo están escritos sus números; se leyeron con el formato elegido")
        default: return ServerWarnings.line(w.code, language: language, detail: w.detail) ?? trf("Aviso del servidor: %s", a[0])
        }
    }

    /// The one word that names the state of the link.
    func linkWord(_ state: LinkState) -> String {
        switch state {
        case .connected: return tr("Conectado")
        case .stale: return tr("Datos antiguos")
        case .offline: return tr("Sin conexión")
        case .wrongServer: return tr("Servidor distinto")
        }
    }

    /// What the banner says when the link is not good; nil when it is. The age of the last good answer is told whenever it is known.
    func linkBanner() -> String? {
        let age = link.ageS(nowMs: nowMs).map { formatDuration(Double($0)) }
        switch linkState {
        case .connected: return nil
        case .stale: return trf("Datos de hace %s: el servidor tarda en responder.", age ?? "?")
        case .offline: return tr("Sin conexión con el servidor.") + (age.map { " " + trf("Datos de hace %s.", $0) } ?? "")
        case .wrongServer: return tr("Esta dirección responde otro servicio, no EH3D-SERVER: compruebe la dirección.") + (age.map { " " + trf("Datos de hace %s.", $0) } ?? "")
        }
    }

    /// What is added to the question of a stop when there is no link: the order may not arrive, and where the sure way is. Empty with a link.
    func offlineStopWarning() -> String {
        offline ? "\n" + tr("Sin conexión con el servidor: la orden de parada puede no llegar. Use la parada física de la máquina.") : ""
    }

    /// What became of a stop that was sent.
    func stopNoteLine(_ note: StopNote) -> String { stopNoteText(note) { tr($0) } }
}

/// The banner under the top of the screen when the link to the server is not good: what is wrong, how old the data is and a button to try again now.
struct LinkBanner: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if let text = model.linkBanner() {
            let color = linkColor(model.linkState)
            HStack {
                Text(text).font(.caption).foregroundColor(color)
                Spacer()
                Button(model.tr("Reintentar ahora")) { model.retryNow() }.font(.caption)
            }.padding(8).frame(maxWidth: .infinity).background(color.opacity(0.2))
        }
    }
}

/// What became of the stops that were sent, one line each.
struct StopNotes: View {
    @ObservedObject var model: AppModel
    var body: some View {
        StopAllResult(model: model)
        // a stop that did not reach the controller stays first and in red until it is closed
        ForEach(model.stopLost.keys.sorted(), id: \.self) { machine in
            HStack {
                Text(model.stopLost[machine] ?? "").font(.callout.weight(.semibold)).foregroundColor(Forge.danger)
                Spacer()
                Button(model.tr("Cerrar")) { model.stopLost[machine] = nil }.font(.caption)
            }.padding(8).frame(maxWidth: .infinity).background(Forge.danger.opacity(0.2))
        }
        ForEach(model.stopNotes, id: \.machineId) { note in
            let color = note.outcome == .confirmed ? Forge.green : note.outcome == .stillWorking ? Forge.danger : note.outcome == .idle ? Forge.dim : Forge.orange
            HStack {
                Text(model.stopNoteLine(note)).font(.caption).foregroundColor(color)
                Spacer()
                Button(model.tr("Cerrar")) { model.dismissStopNote(note.machineId) }.font(.caption)
            }.padding(8).frame(maxWidth: .infinity).background(color.opacity(0.2))
        }
    }
}

/// How every machine ended after the stop of all: kept above the page until the person closes it, red when a machine needs a look.
struct StopAllResult: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if model.stopAllWaiting {
            Text(model.tr("Parada de todas enviada: esperando el resultado de cada máquina.")).font(.callout).foregroundColor(Forge.orange).padding(8).frame(maxWidth: .infinity)
        }
        if model.stopAll != nil || model.stopAllFailed {
            let bad = model.stopAllFailed || model.stopAll?.needsAttention == true
            VStack(alignment: .leading, spacing: 4) {
                Text(model.tr("Resultado de la parada de todas")).font(.subheadline.weight(.semibold)).foregroundColor(Forge.text)
                if model.stopAllFailed && !model.stopAllAskedEach {
                    Text(model.tr("La parada de todas NO ha dado resultado y la app no conocía ninguna máquina: no se ha podido pedir ninguna parada. Use la parada física de cada máquina.")).font(.callout.weight(.semibold)).foregroundColor(Forge.danger)
                }
                if model.stopAllFailed && model.stopAllAskedEach {
                    Text(model.tr("El servidor no ha dado el resultado de la parada de todas. Se ha pedido la parada máquina por máquina y nada está confirmado: mire cada máquina y use su parada física.")).font(.callout.weight(.semibold)).foregroundColor(Forge.danger)
                }
                if let report = model.stopAll {
                    if report.machines.isEmpty { Text(model.tr("El servidor no tiene ninguna máquina que pueda parar.")).font(.caption).foregroundColor(Forge.text) }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(report.machines) { m in
                                Text("\(m.name): \(stopWord(m, model.tr))" + (!m.fine && !m.detail.isEmpty ? " (\(m.detail))" : "")).font(.caption)
                                    .foregroundColor(m.outcome == "stopped" ? Forge.green : m.outcome == "idle" ? Forge.dim : m.outcome == "asked" ? Forge.orange : Forge.danger)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }.frame(maxHeight: min(CGFloat(report.machines.count) * 34, 200))
                    Text(model.tr("Es una parada por programa, no una parada de emergencia física. Mire las máquinas.")).font(.caption).foregroundColor(Forge.dim)
                }
                Button(model.tr("Cerrar")) { model.dismissStopAll() }.font(.caption)
            }.padding(8).frame(maxWidth: .infinity, alignment: .leading).background((bad ? Forge.danger : Forge.green).opacity(0.2))
        }
    }
}

/// The facts of one view: what it does, how long it takes, how far the axes go and what looks wrong.
struct SummaryFacts: View {
    @ObservedObject var model: AppModel
    let view: JobView
    var body: some View {
        let s = startSummary(view)
        VStack(alignment: .leading, spacing: 4) {
            if !view.name.isEmpty { Text(view.name).font(.subheadline.weight(.semibold)).foregroundColor(Forge.text) }
            Text(model.trf("%d agujeros o trazados con %d herramientas", s.count, s.tools)).foregroundColor(Forge.text)
            if let size = s.sizeMm, size.count >= 2 { Text(model.tr("Tamaño del trabajo") + ": " + plain(size[0]) + " x " + plain(size[1]) + " mm").foregroundColor(Forge.text) }
            if let seconds = s.seconds { Text(model.tr("Tiempo estimado") + ": " + formatDuration(seconds)).foregroundColor(Forge.text) }
            if let reach = s.reach {
                Text(s.outOfCourse ? model.tr("Simulación en seco: el plan exacto sale del recorrido de un eje") : model.tr("Simulación en seco: el plan exacto queda dentro del recorrido de cada eje"))
                    .foregroundColor(s.outOfCourse ? Forge.danger : Forge.green)
                Text(model.tr("Alcance de los ejes (mm desde los finales)") + ": " + reachLine(reach)).font(.caption).foregroundColor(Forge.dim)
            }
            if view.cutterApplied { Text(model.tr("Las trayectorias mostradas están desplazadas el radio de la fresa: este es el camino que se corta.")).font(.caption).foregroundColor(Forge.dim) }
            ForEach(Array(s.warnings.enumerated()), id: \.offset) { _, w in Text(model.warningText(w)).foregroundColor(Forge.orange) }
        }
    }
}

/// The summary before a job is sent, with the button that sends it held and the one that cancels. `views` are one or two (a drilling and a routing pair).
struct SendSummarySheet: View {
    @ObservedObject var model: AppModel
    let views: [JobView]
    let onSend: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.tr("Revise antes de enviar")).font(.title3.weight(.bold)).foregroundColor(Forge.text)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(views.enumerated()), id: \.offset) { _, v in SummaryFacts(model: model, view: v) }
                    Text(model.tr("Desde el móvil no se puede iniciar. El trabajo queda retenido hasta que se inicie en Studio o en el panel de la máquina.")).font(.caption).foregroundColor(Forge.dim)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button(model.tr("Cancelar")) { onCancel() }.buttonStyle(.bordered)
                Spacer()
                Button(model.tr("Enviar retenido")) { onSend() }.prominent()
            }
        }
        .padding(16)
        .background(Forge.background.ignoresSafeArea())
        .preferredColorScheme(Forge.theme.light ? .light : .dark)
    }
}
