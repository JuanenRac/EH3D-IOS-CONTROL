// =============================================================================
// EH3D-IOS-CONTROL - App/BambuViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// An order that waits for the second touch.
private struct BambuAsk {
    let question: String
    let name: String
    let body: String
}

/// The orders of a Bambu printer, for an operator: only the groups the server opens are drawn, and heating, pause and stop are asked twice. The server gives them only to its simulated printer so far.
struct BambuOrdersBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var fan = ""
    @State private var bed = false
    @State private var target = ""
    @State private var seconds = ""
    @State private var asked: BambuAsk?

    var body: some View {
        if model.canOperate {
            if w.bambu.any { controls } else {
                Text(model.tr("Las órdenes a esta impresora están apagadas en el servidor.")).font(.caption).foregroundColor(Forge.dim)
            }
        }
    }

    private var controls: some View {
        let state = w.bambu
        let maxC = bed ? state.bedMaxC : state.nozzleMaxC
        let targetC = BambuOrders.wholeWithin(target, 0, maxC)
        let time = BambuOrders.wholeWithin(seconds, 1, state.heatMaxS)
        let percent = BambuOrders.wholeWithin(fan, 0, 100)
        return VStack(alignment: .leading, spacing: 8) {
            Title(model.tr("Órdenes Bambu Lab"))
            if state.lightFan {
                HStack {
                    Button(model.tr("Encender la luz")) { model.bambuOrder(w, "light", BambuOrders.lightBody(on: true)) }
                    Button(model.tr("Apagar la luz")) { model.bambuOrder(w, "light", BambuOrders.lightBody(on: false)) }
                }
                .buttonStyle(.bordered).disabled(!model.canOrder)
                TextField(model.tr("Ventilador de pieza (0 a 100 %)"), text: $fan).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Button(model.tr("Fijar el ventilador")) { if let percent { model.bambuOrder(w, "fan", BambuOrders.fanBody(percent: percent)) } }
                    .buttonStyle(.bordered).disabled(!model.canOrder || percent == nil)
            }
            if state.temperature {
                Picker(selection: $bed) {
                    Text(model.tr("Boquilla")).tag(false)
                    Text(model.tr("Cama")).tag(true)
                } label: { EmptyView() }
                .pickerStyle(.segmented)
                TextField(model.trf("Temperatura en °C (0 apaga, hasta %d)", maxC), text: $target).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                TextField(model.trf("Segundos encendido (hasta %d)", state.heatMaxS), text: $seconds).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Button(model.tr("Enviar la temperatura")) {
                    if let targetC {
                        asked = BambuAsk(question: model.tr("¿Enviar esta temperatura a la impresora?"), name: "temperature",
                                         body: BambuOrders.temperatureBody(heater: bed ? "bed" : "nozzle", targetC: targetC, seconds: time ?? 0))
                    }
                }
                .buttonStyle(.bordered).disabled(!model.canOrder || targetC == nil || (targetC != 0 && time == nil))
            }
            if state.printControl {
                HStack {
                    Button(model.tr("Pausar la impresión")) { asked = BambuAsk(question: model.tr("¿Pausar la impresión?"), name: "print", body: BambuOrders.printBody(action: "pause")) }
                    Button(model.tr("Detener la impresión")) { asked = BambuAsk(question: model.tr("¿Detener la impresión? No se puede reanudar."), name: "print", body: BambuOrders.printBody(action: "stop")) }
                }
                .buttonStyle(.bordered)
            }
        }
        .confirmationDialog(model.tr("Órdenes Bambu Lab"), isPresented: Binding(get: { asked != nil }, set: { if !$0 { asked = nil } }), titleVisibility: .visible, presenting: asked) { ask in
            Button(model.tr("ENVIAR"), role: .destructive) { model.bambuOrder(w, ask.name, ask.body) }
            Button(model.tr("No enviar"), role: .cancel) {}
        } message: { ask in
            Text(ask.question)
        }
    }
}
