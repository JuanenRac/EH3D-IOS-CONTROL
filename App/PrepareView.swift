// =============================================================================
// EH3D-IOS-CONTROL - App/PrepareView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the page that prepares a job: what to do (drilling, routing, both or a free G-code program), the file from the phone, its tools with their count, the ones switched off,
// the tool to start at, and the button that sends it held. Nothing is started from the phone: that is done in Studio or on the panel of the machine (the same as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import UniformTypeIdentifiers
import Eh3dCore

func workName(_ work: Work, _ tr: (String) -> String) -> String {
    switch work {
    case .drill: return tr("Taladrado")
    case .route: return tr("Fresado")
    case .both: return tr("Ambos")
    case .gcode: return tr("G-code")
    }
}

/// The tools of a side that the job will leave out, after the ones switched off and the start.
func sideSkipped(_ st: SideState) -> [Int] { st.view.map { Prepare.skipTools(order: Prepare.toolOrder($0), off: st.off, startAt: st.startAt) } ?? [] }

/// True when the work chosen can be started: every file it needs is planned and has something left to do.
func prepareReady(_ p: PrepareUi) -> Bool {
    if p.loading || p.busy { return false }
    func sideReady(_ st: SideState) -> Bool {
        guard let view = st.view else { return false }
        // with tools left out, not before the server has planned the job without them
        return st.error.isEmpty && Prepare.summaryView(st) != nil && !Prepare.nothingLeft(order: Prepare.toolOrder(view), skipped: sideSkipped(st))
    }
    switch p.work {
    case .drill: return sideReady(p.drill)
    case .route: return sideReady(p.route)
    case .both: return sideReady(p.drill) && sideReady(p.route)
    case .gcode: return p.gcodeError.isEmpty && (p.gcodeView?.items ?? 0) > 0
    }
}

private enum PickTarget { case file(Side), table(Side), program }

struct PrepareView: View {
    @ObservedObject var model: AppModel
    let machineId: String
    @State private var askSend = false
    @State private var target: PickTarget?
    @State private var picking = false
    @State private var skipText = ""

    var body: some View {
        let machine = model.fleet.machine(machineId)
        let connection = machine?.connection ?? ""
        let p = model.prepare
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Preparar trabajo")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(machine?.name ?? "").font(.caption).foregroundColor(Forge.dim)
                if !model.canOperate { Card(accent: Forge.orange) { Text(model.tr("Su usuario solo puede ver: no puede hacer esto.")).foregroundColor(Forge.orange) } }
                Card {
                    Title(model.tr("Qué se hace"))
                    Picker("", selection: Binding(get: { model.prepare.work }, set: { model.setWork($0) })) {
                        ForEach(Prepare.works(connection), id: \.self) { w in Text(workName(w, model.tr)).tag(w) }
                    }.pickerStyle(.segmented)
                    if p.work == .both { Text(model.tr("Son dos trabajos, uno detrás de otro: los dos quedan retenidos y se inician en Studio o en el panel de la máquina.")).font(.caption).foregroundColor(Forge.dim) }
                    if connection == "node" { Text(model.tr("Esta máquina solo admite taladrado y fresado.")).font(.caption).foregroundColor(Forge.dim) }
                    if connection == "grbl" { Text(model.tr("Esta máquina es un controlador GRBL: solo admite G-code.")).font(.caption).foregroundColor(Forge.dim) }
                }
                if p.work == .drill || p.work == .both { sideCard(.drill, p.drill) }
                if p.work == .route || p.work == .both { sideCard(.route, p.route) }
                if p.work == .gcode { gcodeCard(p) }
                // with the question before sending switched off, what it would have said is on the page
                if !model.confirmStart { ForEach(Array(planned(p).enumerated()), id: \.offset) { _, v in SummaryFacts(model: model, view: v) } }
                Button { if model.confirmStart && !planned(p).isEmpty { askSend = true } else { model.sendPrepared(machineId) } } label: { Text(p.busy ? model.tr("Enviando…") : model.tr("Enviar retenido")).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8) }
                    .prominent().disabled(!model.canOrder || !prepareReady(p))
                Text(model.tr("Desde el móvil no se puede iniciar. El trabajo queda retenido hasta que se inicie en Studio o en el panel de la máquina.")).font(.caption).foregroundColor(Forge.dim)
            }.padding(.horizontal, 16)
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first, let t = target else { return }
            switch t {
            case .file(let side): model.pickFile(machineId, side, url)
            case .table(let side): model.pickTable(machineId, side, url)
            case .program: model.pickProgram(machineId, url)
            }
        }
        .onAppear { skipText = String(model.prepare.skip) }
        .onChange(of: model.prepare.gcode) { _ in skipText = String(model.prepare.skip) }
        // sending shows the summary of the plan (what it does, how long, how far the axes go, what looks wrong) unless the person turned it off
        .sheet(isPresented: $askSend) {
            SendSummarySheet(model: model, views: planned(p), onSend: { askSend = false; model.sendPrepared(machineId) }, onCancel: { askSend = false })
        }
    }

    private func pick(_ t: PickTarget) { target = t; picking = true }

    /// The plans the server made from what was chosen: the views the summary shows before the job is sent.
    private func planned(_ p: PrepareUi) -> [JobView] {
        switch p.work {
        case .gcode: return [p.gcodeView].compactMap { $0 }
        case .drill: return [Prepare.summaryView(p.drill)].compactMap { $0 }
        case .route: return [Prepare.summaryView(p.route)].compactMap { $0 }
        case .both: return [Prepare.summaryView(p.drill), Prepare.summaryView(p.route)].compactMap { $0 }
        }
    }

    @ViewBuilder private func sideCard(_ side: Side, _ st: SideState) -> some View {
        Card {
            Title(side == .drill ? model.tr("Archivo de taladrado") : model.tr("Archivo de fresado"))
            Text(st.fileName.isEmpty ? model.tr("Ningún archivo") : st.fileName).font(.headline).foregroundColor(Forge.text)
            HStack(spacing: 8) {
                Button(model.tr("Elegir archivo")) { pick(.file(side)) }.prominent().disabled(!model.canOperate)
                Button(model.tr("Tabla de herramientas")) { pick(.table(side)) }.buttonStyle(.bordered).disabled(!model.canOperate)
            }
            if !st.tableName.isEmpty { Text(model.trf("Tabla: %s", st.tableName)).font(.caption).foregroundColor(Forge.dim) }
            if side == .drill && st.hasFile { drillFormatChoice() }
            if !st.error.isEmpty { Text(st.error).foregroundColor(Forge.orange) }
            if let view = st.view { toolsList(side, st, view) }
        }
    }

    /// The number format of a drilling file that does not declare one: nothing is chosen until the person taps one.
    @ViewBuilder private func drillFormatChoice() -> some View {
        Text(model.tr("Formato numérico del archivo de taladrado")).font(.subheadline).foregroundColor(Forge.text)
        Text(model.tr("Solo para un archivo que no lo declara: lo que declara el archivo manda.")).font(.caption).foregroundColor(Forge.dim)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach([""] + Prepare.drillFormats, id: \.self) { format in
                Button(format.isEmpty ? model.tr("Sin elegir") : format) { model.chooseDrillFormat(machineId, format) }
                    .buttonStyle(.bordered).tint(model.drillFormat == format ? Forge.amber : Forge.dim).disabled(!model.canOperate)
            }
        }
    }

    @ViewBuilder private func toolsList(_ side: Side, _ st: SideState, _ view: JobView) -> some View {
        let order = Prepare.toolOrder(view)
        let skipped = Prepare.skipTools(order: order, off: st.off, startAt: st.startAt)
        let diameters = side == .drill ? Prepare.declaredDiameters(st.text) : [:]
        let unit = Prepare.drillUnitKnown(st.text) ? " mm" : ""   // a file that says no unit is not told as millimetres
        Title(model.tr("Herramientas del archivo"))
        Text(model.tr("Apague las que no quiera hacer. Con «Empezar aquí» se omiten las anteriores en el orden del trabajo.")).font(.caption).foregroundColor(Forge.dim)
        ForEach(order, id: \.self) { number in
            let tool = view.tools.first { $0.number == number }
            let count = tool?.count ?? (side == .drill ? view.holes.filter { $0.tool == number }.count : view.paths.filter { $0.pen == number }.count)
            let left = skipped.contains(number)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading) {
                        Text(toolLine(side, number, count, tool, diameters[number], unit)).font(.subheadline).foregroundColor(left ? Forge.dim : Forge.text)
                        if left && !st.off.contains(number) { Text(model.tr("Se omite: va antes de la herramienta de inicio.")).font(.caption).foregroundColor(Forge.dim) }
                    }
                    Spacer()
                    Button(model.tr("Empezar aquí")) { model.toggleStartAt(machineId, side, number) }
                        .buttonStyle(.bordered).tint(st.startAt == number ? Forge.amber : Forge.dim).disabled(st.off.contains(number))
                    Toggle("", isOn: Binding(get: { !st.off.contains(number) }, set: { _ in model.toggleToolOff(machineId, side, number) })).labelsHidden().disabled(!model.canOperate)
                }
            }
        }
        if order.allSatisfy({ skipped.contains($0) }) {
            Text(model.tr("No queda nada por hacer: todas las herramientas están desactivadas o el trabajo ya está hecho.")).foregroundColor(Forge.orange)
        } else if let planned = Prepare.summaryView(st) {
            // the time is the one of the plan without the tools left out; until it arrives none is shown
            Text(model.trf("Se harán %d de %d herramientas · estimado %s", order.filter { !skipped.contains($0) }.count, order.count, formatDuration(planned.estimateS))).font(.caption).foregroundColor(Forge.dim)
        }
        if !view.spindleWarnings.isEmpty { JobNotes(model: model, view: view) }
    }

    private func toolLine(_ side: Side, _ number: Int, _ count: Int, _ tool: ToolView?, _ diameter: Double?, _ unit: String) -> String {
        var parts = ["T\(number)"]
        if let d = diameter { parts.append(String(format: "Ø %.2f", d) + unit) }
        parts.append(side == .drill ? model.trf("%d agujeros", count) : model.trf("%d trazados", count))
        if let t = tool, t.spindleRpm > 0 { parts.append("\(t.spindleRpm) rpm") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private func gcodeCard(_ p: PrepareUi) -> some View {
        Card {
            Title(model.tr("Programa G-code"))
            Text(p.gcodeName.isEmpty ? model.tr("Ningún archivo") : p.gcodeName).font(.headline).foregroundColor(Forge.text)
            Button(model.tr("Elegir archivo")) { pick(.program) }.prominent().disabled(!model.canOperate)
            if !p.gcodeError.isEmpty { Text(p.gcodeError).foregroundColor(Forge.orange) }
            if !p.gcode.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.tr("Empezar desde la línea")).font(.caption).foregroundColor(Forge.dim)
                    TextField("0", text: $skipText).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        .onChange(of: skipText) { v in
                            let digits = String(v.filter { $0.isNumber }.prefix(7))
                            if digits != v { skipText = digits }
                            model.setSkip(machineId, Int(digits) ?? 0)
                        }
                }
                Text(model.trf("El programa tiene %d líneas. Con una línea mayor que 0 la máquina espera su confirmación antes del primer movimiento.", Prepare.lineCount(p.gcode))).font(.caption).foregroundColor(Forge.dim)
                Toggle(isOn: Binding(get: { model.prepare.restoreOutputs }, set: { model.setRestoreOutputs($0) })) {
                    VStack(alignment: .leading) {
                        Text(model.tr("Volver a activar el refrigerante")).foregroundColor(Forge.text)
                        Text(model.tr("Este interruptor es solo para el refrigerante. El husillo no depende de él: si el programa lo tenía encendido, cuente con que ARRANCA de nuevo al confirmar la reanudación. Apártese de la máquina y compruebe que gira antes de que la herramienta llegue a la pieza.")).font(.caption).foregroundColor(Forge.dim)
                    }
                }.disabled(!model.canOperate)
            }
            if let v = p.gcodeView {
                Text(model.trf("%d líneas se enviarán · estimado %s", v.items, formatDuration(v.estimateS))).foregroundColor(Forge.text)
                if let b = v.bounds, b.count >= 4 { Text(model.trf("Zona: X %.1f a %.1f · Y %.1f a %.1f mm", b[0], b[2], b[1], b[3])).font(.caption).foregroundColor(Forge.dim) }
                if !v.spindleWarnings.isEmpty { JobNotes(model: model, view: v) }
            }
        }
    }
}
