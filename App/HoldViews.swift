// EH3D-IOS-CONTROL - moving a CNC machine by hand and the test fire of a laser from the phone (the port of the Android app's HoldScreens.kt): the person first confirms apart,
// then each move or pulse goes only while a finger stays on its button; and the pairing with the server by the QR code of Studio (the port of PairingScreens.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import SwiftUI
import VisionKit
import Eh3dCore

/// A button that acts only while it is held: `down` when the finger lands on it, `up` when it leaves (or the gesture is taken away).
struct HeldButton: View {
    let label: String
    let enabled: Bool
    let active: Bool
    let down: () -> Void
    let up: () -> Void
    /// True while the gesture of the finger is alive. The system puts it back to false when the finger leaves and also when it takes the gesture away (the page scrolls, a call
    /// comes in, the app leaves the screen), which the end of a gesture does not tell.
    @GestureState private var touching = false
    @State private var pressed = false

    var body: some View {
        Text(label)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(RoundedRectangle(cornerRadius: 10).fill(!enabled ? Forge.dim : active ? Forge.danger : Forge.amber))
            .foregroundColor(enabled && active ? Forge.onHeld : Forge.onAccent)
            .gesture(DragGesture(minimumDistance: 0).updating($touching) { _, state, _ in state = true })
            .onChange(of: touching) { now in
                if now { if enabled && !pressed { pressed = true; down() } }
                else if pressed { pressed = false; up() }
            }
            .onDisappear { if pressed { pressed = false; up() } }
    }
}

/// The block of a machine that moves by hand (CNC) or fires a test pulse (laser), for an operator, with no latch. Nothing is shown before the person confirms apart, every time the control is armed.
/// With the switch of the server off the block only says so.
struct HoldBlock: View {
    @ObservedObject var model: AppModel
    let w: WorkMachine
    @State private var asking = false
    @State private var step: Double? = nil

    var body: some View {
        let jog = HoldToRun.jogs(w.plugin)
        let fire = HoldToRun.fires(w.plugin)
        if (jog || fire) && model.canOperate && !w.latched {
            let hs = model.holdSettings
            let current = step.flatMap { hs.stepsMm.contains($0) ? $0 : nil } ?? hs.stepsMm[1]
            let held = model.holding == w.id
            let confirmed = model.handUnlocked.contains(w.id)
            let free = model.holding == nil && model.canOrder
            let title = jog ? model.tr("Mover a mano") : model.tr("Disparo de prueba")
            VStack(alignment: .leading, spacing: 8) {
                Title(title)
                if model.handMotionOff {
                    Text(model.tr("El movimiento a mano y el disparo de prueba están apagados en este servidor. Un administrador puede activarlos en los ajustes de seguridad (hand_motion_enabled).")).font(.caption).foregroundColor(Forge.amber)
                } else if !confirmed {
                    Button { asking = true } label: { Text(title).frame(maxWidth: .infinity) }.buttonStyle(.bordered).disabled(!model.canOrder)
                } else {
                    Text(model.tr("Mantenga pulsado el botón: la máquina solo se mueve mientras lo pulsa y se para al soltarlo.")).font(.caption).foregroundColor(Forge.dim)
                    if jog {
                        HStack {
                            Text(model.tr("Paso (mm)")).font(.caption).foregroundColor(Forge.dim)
                            ForEach(hs.stepsMm, id: \.self) { mm in
                                Button((mm == current ? "• " : "") + HoldSettings.number(mm)) { step = mm }.disabled(held).foregroundColor(mm == current ? Forge.amber : Forge.text)
                            }
                        }
                        ForEach(["x", "y", "z"], id: \.self) { axis in
                            HStack(spacing: 8) {
                                ForEach([-1.0, 1.0], id: \.self) { sign in
                                    HeldButton(label: (sign < 0 ? "−" : "+") + axis.uppercased(), enabled: free || held, active: held,
                                               down: { model.holdDown(w, route: HoldToRun.jogRoute) { HoldToRun.jogBody(axis: axis, distanceMm: sign * current, feed: hs.feed, hold: $0) } },
                                               up: { model.holdUp() })
                                }
                            }
                        }
                    } else {
                        Text(model.trf("Pulso de %s %% durante %s s.", HoldSettings.number(hs.firePct), HoldSettings.number(hs.fireSeconds))).font(.caption).foregroundColor(Forge.dim)
                        HeldButton(label: model.tr("Mantener para disparar"), enabled: free || held, active: held,
                                   down: { model.holdDown(w, route: HoldToRun.fireRoute) { HoldToRun.fireBody(powerPct: hs.firePct, seconds: hs.fireSeconds, hold: $0) } },
                                   up: { model.holdUp() })
                    }
                    Button(model.tr("Terminar")) { model.holdUp(); model.lockHand(w.id) }
                }
            }
            .onAppear { model.readHandMotion() }
            .onDisappear { model.lockHand(w.id) }
            .confirmationDialog(title, isPresented: $asking, titleVisibility: .visible) {
                Button(model.tr("CONFIRMAR"), role: .destructive) { model.unlockHand(w.id) }
                Button(model.tr("Cancelar"), role: .cancel) {}
            } message: {
                Text(jog ? model.tr("¿Mover la máquina a mano desde el móvil? Compruebe que nadie está en la zona de trabajo y que ve la máquina.") : model.tr("¿Disparar el láser desde el móvil? Compruebe que la tapa está cerrada, que el aire funciona y que ve la máquina."))
            }
        }
    }
}

/// The settings of the hold-to-run in the page More (the port of the Android app's HoldSettingsCard).
struct HoldSettingsCard: View {
    @ObservedObject var model: AppModel
    @State private var steps = ""
    @State private var feed = ""
    @State private var pct = ""
    @State private var seconds = ""
    @State private var said = ""

    private func fill(_ s: HoldSettings) {
        steps = s.stepsText(); feed = HoldSettings.number(s.feed); pct = HoldSettings.number(s.firePct); seconds = HoldSettings.number(s.fireSeconds)
    }

    var body: some View {
        Card {
            Title(model.tr("Mover a mano y disparo de prueba"))
            Text(model.tr("El servidor limita cada movimiento y cada disparo con sus propios topes.")).font(.caption).foregroundColor(Forge.dim)
            TextField(model.tr("Pasos del movimiento a mano (mm, tres valores)"), text: $steps).keyboardType(.numbersAndPunctuation)
            TextField(model.tr("Avance del movimiento a mano (mm/min)"), text: $feed).keyboardType(.decimalPad)
            TextField(model.tr("Potencia del disparo de prueba (%)"), text: $pct).keyboardType(.decimalPad)
            TextField(model.tr("Duración del disparo de prueba (s)"), text: $seconds).keyboardType(.decimalPad)
            HStack {
                Button(model.tr("Guardar los ajustes")) {
                    if let next = HoldSettings.of(steps: steps, feed: feed, firePct: pct, fireSeconds: seconds) { model.setHoldSettings(next) { said = model.tr("Ajustes guardados.") } }
                    else { said = model.tr("Algún valor no es válido: tres pasos de 0,001 a 1000 mm, avance de 1 a 30000 mm/min, duración de 0,01 a 10 s y potencia de 0,1 a 100 %.") }
                }.buttonStyle(.bordered)
                Button(model.tr("Valores por defecto")) { model.setHoldSettings(HoldSettings()) { fill(HoldSettings()); said = model.tr("Ajustes guardados.") } }
            }
            if !said.isEmpty { Text(said).font(.caption).foregroundColor(Forge.amber) }
        }
        .onAppear { fill(model.holdSettings) }
    }
}

/// The camera of the phone reading the QR code of Studio with the scanner of the system (VisionKit): the first QR code it sees is handed over and the sheet closes.
struct QRScannerView: UIViewControllerRepresentable {
    let found: (String) -> Void

    static var available: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced, recognizesMultipleItems: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) { controller.stopScanning() }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let found: (String) -> Void
        private var done = false
        init(found: @escaping (String) -> Void) { self.found = found }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let text = code.payloadStringValue, !text.isEmpty {
                    done = true
                    dataScanner.stopScanning()
                    found(text)
                    return
                }
            }
        }
    }
}

/// The pairing with the server by the QR code of Studio, and the switch of the pinning (on by default).
struct PairingCard: View {
    @ObservedObject var model: AppModel
    /// The server to pair, on the first screen; nil: the one the app is using.
    var server: String? = nil
    private var host: String { server ?? model.serverHost }
    @State private var text = ""
    @State private var said = ""
    @State private var scanning = false

    var body: some View {
        Card {
            Title(model.tr("Emparejar con el servidor"))
            Toggle(model.tr("Anclar el certificado del servidor"), isOn: Binding(get: { model.pinServerKey }, set: { model.setPinServerKey($0) })).foregroundColor(Forge.text)
            Text(model.tr("Activado por defecto. Apagado, el móvil confía en las autoridades del sistema y no guarda la clave del servidor.")).font(.caption).foregroundColor(Forge.dim)
            if host.isEmpty {
                Text(model.tr("Primero indique la dirección del servidor.")).font(.caption).foregroundColor(Forge.dim)
            } else {
                Text(model.tr("Escanee el código QR de Studio con la cámara o pegue su texto (eh3d-pin:...). El móvil solo aceptará el certificado del servidor con esa clave.")).font(.caption).foregroundColor(Forge.dim)
                // the camera only fills the box: Emparejar still checks that the code names this server
                Button(model.tr("Escanear el código QR con la cámara")) {
                    if QRScannerView.available { scanning = true } else { said = model.tr("No se leyó ningún código.") }
                }.buttonStyle(.bordered)
                TextField(model.tr("Texto del código QR"), text: $text).textInputAutocapitalization(.never).autocorrectionDisabled(true)
                Button(model.tr("Emparejar")) {
                    model.withPhoneLock {
                        if model.pairServer(text, host: host) { said = model.tr("Emparejado: se aceptará el certificado con esa clave."); text = "" }
                        else { said = model.tr("Ese texto no es un código de emparejamiento de EH3D para este servidor.") }
                    }
                }.buttonStyle(.bordered).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                if !said.isEmpty { Text(said).font(.caption).foregroundColor(Forge.amber) }
                ForEach(model.serverPins(for: host), id: \.self) { pin in Text(pin).font(.caption).foregroundColor(Forge.dim) }
                if !model.serverPins(for: host).isEmpty { Button(model.tr("Olvidar el emparejamiento")) { model.forgetPairing(host: host) } }
            }
        }
        .sheet(isPresented: $scanning) {
            VStack(spacing: 8) {
                Text(model.tr("Apunte la cámara al código QR de Studio")).font(.caption).foregroundColor(Forge.dim).padding(.top, 12)
                QRScannerView { read in
                    text = read.trimmingCharacters(in: .whitespacesAndNewlines)
                    said = ""
                    scanning = false
                }
                Button(model.tr("Cancelar")) { scanning = false }.padding(.bottom, 12)
            }
        }
    }
}
