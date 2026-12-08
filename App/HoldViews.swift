// EH3D-IOS-CONTROL - moving a CNC machine by hand and the test fire of a laser from the phone (the port of the Android app's HoldScreens.kt): the person first confirms apart,
// then each move or pulse goes only while a finger stays on its button; and the pairing with the server by the QR code of Studio (the port of PairingScreens.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import SwiftUI
import Eh3dCore

/// A button that acts only while it is held: `down` when the finger lands on it, `up` when it leaves.
struct HeldButton: View {
    let label: String
    let enabled: Bool
    let active: Bool
    let down: () -> Void
    let up: () -> Void
    @State private var pressed = false

    var body: some View {
        Text(label)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(RoundedRectangle(cornerRadius: 10).fill(!enabled ? Forge.dim : active ? Forge.danger : Forge.amber))
            .foregroundColor(.black)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in if enabled && !pressed { pressed = true; down() } }
                    .onEnded { _ in if pressed { pressed = false; up() } }
            )
            .onDisappear { if pressed { pressed = false; up() } }
    }
}

/// The block of a machine that moves by hand (CNC) or fires a test pulse (laser), for an operator, with no latch. Nothing is shown before the person confirms apart.
struct HoldBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var confirmed = false
    @State private var asking = false
    @State private var step = HoldToRun.jogStepsMm[1]

    var body: some View {
        let jog = HoldToRun.jogs(w.plugin)
        let fire = HoldToRun.fires(w.plugin)
        if (jog || fire) && model.canOperate && !w.latched {
            let held = model.holding == w.id
            let free = model.holding == nil && model.canOrder
            let title = jog ? model.tr("Mover a mano") : model.tr("Disparo de prueba")
            VStack(alignment: .leading, spacing: 8) {
                Title(title)
                if !confirmed {
                    Button { asking = true } label: { Text(title).frame(maxWidth: .infinity) }.buttonStyle(.bordered).disabled(!model.canOrder)
                } else {
                    Text(model.tr("Mantenga pulsado el botón: la máquina solo se mueve mientras lo pulsa y se para al soltarlo.")).font(.caption).foregroundColor(Forge.dim)
                    if jog {
                        HStack {
                            Text(model.tr("Paso (mm)")).font(.caption).foregroundColor(Forge.dim)
                            ForEach(HoldToRun.jogStepsMm, id: \.self) { mm in
                                Button((mm == step ? "• " : "") + String(mm)) { step = mm }.disabled(held).foregroundColor(mm == step ? Forge.amber : Forge.text)
                            }
                        }
                        ForEach(["x", "y", "z"], id: \.self) { axis in
                            HStack(spacing: 8) {
                                ForEach([-1.0, 1.0], id: \.self) { sign in
                                    HeldButton(label: (sign < 0 ? "−" : "+") + axis.uppercased(), enabled: free || held, active: held,
                                               down: { model.holdDown(w, route: HoldToRun.jogRoute) { HoldToRun.jogBody(axis: axis, distanceMm: sign * step, feed: HoldToRun.jogFeed, hold: $0) } },
                                               up: { model.holdUp() })
                                }
                            }
                        }
                    } else {
                        Text(model.trf("Pulso de %s %% durante %s s.", String(HoldToRun.firePowerPct), String(HoldToRun.fireSeconds))).font(.caption).foregroundColor(Forge.dim)
                        HeldButton(label: model.tr("Mantener para disparar"), enabled: free || held, active: held,
                                   down: { model.holdDown(w, route: HoldToRun.fireRoute) { HoldToRun.fireBody(powerPct: HoldToRun.firePowerPct, seconds: HoldToRun.fireSeconds, hold: $0) } },
                                   up: { model.holdUp() })
                    }
                    Button(model.tr("Terminar")) { model.holdUp(); confirmed = false }
                }
            }
            .confirmationDialog(title, isPresented: $asking, titleVisibility: .visible) {
                Button(model.tr("CONFIRMAR"), role: .destructive) { confirmed = true }
                Button(model.tr("Cancelar"), role: .cancel) {}
            } message: {
                Text(jog ? model.tr("¿Mover la máquina a mano desde el móvil? Compruebe que nadie está en la zona de trabajo y que ve la máquina.") : model.tr("¿Disparar el láser desde el móvil? Compruebe que la tapa está cerrada, que el aire funciona y que ve la máquina."))
            }
        }
    }
}

/// The pairing with the server by the QR code of Studio, and the switch of the pinning (on by default).
struct PairingCard: View {
    @ObservedObject var model: AppModel
    @State private var text = ""
    @State private var said = ""

    var body: some View {
        Card {
            Title(model.tr("Emparejar con el servidor"))
            Toggle(model.tr("Anclar el certificado del servidor"), isOn: Binding(get: { model.pinServerKey }, set: { model.setPinServerKey($0) })).foregroundColor(Forge.text)
            Text(model.tr("Activado por defecto. Apagado, el móvil confía en las autoridades del sistema y no guarda la clave del servidor.")).font(.caption).foregroundColor(Forge.dim)
            if model.serverHost.isEmpty {
                Text(model.tr("Primero indique la dirección del servidor.")).font(.caption).foregroundColor(Forge.dim)
            } else {
                Text(model.tr("Pegue el texto del código QR de Studio (eh3d-pin:...). El móvil solo aceptará el certificado del servidor con esa clave.")).font(.caption).foregroundColor(Forge.dim)
                TextField(model.tr("Texto del código QR"), text: $text).textInputAutocapitalization(.never).autocorrectionDisabled(true)
                Button(model.tr("Emparejar")) {
                    if model.pairServer(text) { said = model.tr("Emparejado: se aceptará el certificado con esa clave."); text = "" }
                    else { said = model.tr("Ese texto no es un código de emparejamiento de EH3D para este servidor.") }
                }.buttonStyle(.bordered).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                if !said.isEmpty { Text(said).font(.caption).foregroundColor(Forge.amber) }
                ForEach(model.serverPins, id: \.self) { pin in Text(pin).font(.caption).foregroundColor(Forge.dim) }
                if !model.serverPins.isEmpty { Button(model.tr("Olvidar el emparejamiento")) { model.forgetPairing() } }
            }
        }
    }
}
