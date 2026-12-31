// =============================================================================
// EH3D-IOS-CONTROL - App/TwoStepView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the card of two-step sign-in in "More": turn it on with an authenticator app, keep the recovery codes, make new ones and turn it off.
// The password and the codes typed here are used for one request and dropped; nothing of this card is stored on the phone.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import UIKit
import Eh3dCore

struct TwoStepCard: View {
    @ObservedObject var model: AppModel
    @State private var password = ""
    @State private var code = ""
    @State private var noApp = false
    /// The secret and the recovery codes are hidden as soon as the app is not the one in front, so the app switcher cannot show them.
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if let status = model.twoStep.status {
            Card {
                Title(model.tr("Inicio de sesión en dos pasos"))
                if !model.twoStep.recovery.isEmpty {
                    Text(model.tr("Códigos de recuperación: guárdelos ahora, no se volverán a mostrar. Cada uno sirve una vez.")).foregroundColor(Forge.orange)
                    Text(scenePhase == .active ? model.twoStep.recovery.joined(separator: "\n") : "••••••").font(.body.monospaced()).foregroundColor(Forge.text).textSelection(.enabled)
                    Button(model.tr("Ya los he guardado")) { model.twoStepSaved() }.prominent()
                } else if let setup = model.twoStep.setup {
                    enrolment(setup)
                } else {
                    account(status)
                }
                if let message = model.twoStep.message { Text(message).font(.caption).foregroundColor(Forge.danger) }
            }
        }
    }

    @ViewBuilder private func enrolment(_ setup: TwoStepSetup) -> some View {
        if let url = URL(string: setup.uri), !setup.uri.isEmpty {
            Button(model.tr("Abrir en la app de autenticación")) { UIApplication.shared.open(url, options: [:]) { opened in noApp = !opened } }.prominent()
        }
        if noApp { Text(model.tr("No hay ninguna app de autenticación en este teléfono: escriba la clave en la de otro aparato.")).font(.caption).foregroundColor(Forge.orange) }
        Text(model.tr("O escriba esta clave en la app de autenticación:")).font(.caption).foregroundColor(Forge.dim)
        Text(scenePhase == .active ? setup.secret : "••••••").font(.body.monospaced()).foregroundColor(Forge.text).textSelection(.enabled)
        TextField(model.tr("Código de 6 cifras de la app"), text: $code).textFieldStyle(.roundedBorder).keyboardType(.numberPad).textContentType(.oneTimeCode)
        Button(model.tr("Confirmar el código")) { model.twoStepEnable(code: code); code = "" }.buttonStyle(.bordered).disabled(code.isEmpty || model.twoStep.busy)
        Button(model.tr("Cancelar")) { code = ""; model.twoStepCancel() }
    }

    @ViewBuilder private func account(_ status: TwoStepStatus) -> some View {
        Text(status.enabled ? model.trf("Activado: al iniciar sesión se pide, además de la contraseña, un código de la app de autenticación. Códigos de recuperación sin usar: %d.", status.recoveryLeft)
                            : model.tr("Apagado. Si lo activa, al iniciar sesión se pedirá además un código de una app de autenticación.")).foregroundColor(Forge.text)
        SecureField(model.tr("Contraseña"), text: $password).textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true)
        if !status.enabled {
            Button(model.tr("Activar")) { model.twoStepBegin(password: password); password = "" }.buttonStyle(.bordered).disabled(password.isEmpty || model.twoStep.busy)
        } else {
            TextField(model.tr("Código de la app de autenticación o código de recuperación"), text: $code).textFieldStyle(.roundedBorder).autocapitalization(.none).disableAutocorrection(true).textContentType(.oneTimeCode)
            let ready = !password.isEmpty && !code.isEmpty && !model.twoStep.busy
            // a change of safety: the unlock of the phone first, like the others
            Button(model.tr("Códigos de recuperación nuevos")) { model.withPhoneLock { model.twoStepNewCodes(password: password, code: code); password = ""; code = "" } }.buttonStyle(.bordered).disabled(!ready)
            Button(model.tr("Desactivar")) { model.withPhoneLock { model.twoStepDisable(password: password, code: code); password = ""; code = "" } }.buttonStyle(.bordered).disabled(!ready)
        }
    }
}
