// =============================================================================
// EH3D-IOS-CONTROL - App/NodeUpdateViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the firmware updates of the drilling nodes on the More page, for an administrator: the registered nodes, the version one of them runs and the update of one of them.
// The update is two steps: the server checks the image and its signature, and the person confirms that very image with the password (and the code) typed again, behind the phone's lock.
import SwiftUI
import UniformTypeIdentifiers
import Eh3dCore

/// The update of one node while it is prepared. It holds no password and no code.
struct NodeFlash {
    let node: String
    var imageName = ""
    var image: Data?
    var signatureName = ""
    var signature = ""
    var checked: CheckedImage?
    var certificate: String?
    var busy = false
    var done = false
    var error: String?
}

struct NodeUpdatesCard: View {
    @ObservedObject var model: AppModel
    let list: NodeUpdateList

    var body: some View {
        Card {
            Title(model.tr("Firmware de los nodos de taladrado"))
            Text(model.tr("Se actualiza con la imagen y la firma de una versión publicada: el servidor las comprueba y el nodo se reinicia. Los nodos se registran en EH3D-STUDIO.")).font(.caption).foregroundColor(Forge.dim)
            if list.nodes.isEmpty { Text(model.tr("No hay ningún nodo registrado para actualizaciones.")).foregroundColor(Forge.text) }
            ForEach(list.nodes, id: \.id) { node in row(node) }
        }
    }

    private func row(_ node: UpdateNode) -> some View {
        let kind = node.kind == "bungard" ? model.tr("Nodo de taladrado") : node.kind == "aux" ? model.tr("Nodo auxiliar de taladrado") : node.kind
        return VStack(alignment: .leading, spacing: 4) {
            Text(node.name).font(.headline).foregroundColor(Forge.text)
            Text(kind + " · " + model.trf("Placa %s · máquina %s", node.board, node.machine)).font(.caption).foregroundColor(Forge.dim)
            if let info = model.updateNodeInfos[node.id] {
                Text(model.trf("Versión instalada: %s", info.version)).foregroundColor(Forge.text)
                if info.takesUpdates { Text(model.tr("El nodo admite actualizaciones desde el servidor.")).font(.caption).foregroundColor(Forge.green) }
                else { Text(model.tr("El nodo no admite actualizaciones desde el servidor: actívelas en su panel.")).font(.caption).foregroundColor(Forge.orange) }
            }
            if let failure = model.updateNodeErrors[node.id] { Text(failure).font(.caption).foregroundColor(Forge.orange) }
            Button(model.tr("Leer la versión")) { model.readUpdateNode(node.id) }.buttonStyle(.bordered).disabled(model.updateNodeReading.contains(node.id))
            if !node.changed.isEmpty { Text(model.trf("Atención: el nodo muestra otro certificado (%s) que el confirmado (%s). No se le ha enviado nada. Si el cambio es suyo, revoque el nodo y regístrelo otra vez en EH3D-STUDIO.", node.changed, node.confirmed)).foregroundColor(Forge.danger) }
            if let flash = model.nodeFlash, flash.node == node.id {
                if node.needsCertificate { NodeCertificateSteps(model: model, node: node, flash: flash) }
                else { NodeFlashSteps(model: model, node: node, flash: flash) }
            }
            else if node.changed.isEmpty { Button(model.tr("Actualizar firmware")) { model.chooseNodeUpdate(node.id) }.buttonStyle(.bordered).disabled(model.nodeFlash?.busy == true) }
        }
    }
}

private struct NodeFlashSteps: View {
    @ObservedObject var model: AppModel
    let node: UpdateNode
    let flash: NodeFlash
    @State private var pickingImage = false
    @State private var pickingSignature = false
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(model.tr("Elegir la imagen (.bin)")) { pickingImage = true }.buttonStyle(.bordered).disabled(flash.busy)
                .fileImporter(isPresented: $pickingImage, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                    if case .success(let urls) = result, let url = urls.first { model.pickNodeImage(url) }
                }
            if !flash.imageName.isEmpty { Text(model.trf("Imagen: %s", flash.imageName)).font(.caption).foregroundColor(Forge.dim) }
            Button(model.tr("Elegir la firma (.sig)")) { pickingSignature = true }.buttonStyle(.bordered).disabled(flash.busy)
                .fileImporter(isPresented: $pickingSignature, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                    if case .success(let urls) = result, let url = urls.first { model.pickNodeSignature(url) }
                }
            if !flash.signatureName.isEmpty { Text(model.trf("Firma: %s", flash.signatureName)).font(.caption).foregroundColor(Forge.dim) }
            Button(model.tr("Comprobar la imagen")) { model.checkNodeImage() }.buttonStyle(.bordered).disabled(flash.busy || flash.image == nil || flash.signature.isEmpty)
            if let checked = flash.checked {
                Text(model.trf("Pasa de la versión %s a la %s (placa %s).", checked.fromVersion, checked.version, checked.board)).foregroundColor(Forge.text)
                Text(model.tr("El servidor guarda la imagen comprobada diez minutos. Aún no se ha escrito nada en el nodo.")).font(.caption).foregroundColor(Forge.dim)
                Button(model.tr("Actualizar el nodo")) { asking = true }.buttonStyle(.borderedProminent).disabled(flash.busy)
            }
            if flash.busy { Text(model.tr("Esperando al servidor: no cierre la app.")).font(.caption).foregroundColor(Forge.amber) }
            if flash.done { Text(model.tr("El nodo se está reiniciando. Lea la versión dentro de un momento para comprobarlo.")).foregroundColor(Forge.green) }
            if let failure = flash.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
            Button(model.tr("Cerrar")) { model.chooseNodeUpdate(nil) }.disabled(flash.busy)
        }
        .sheet(isPresented: $asking) {
            if let checked = flash.checked {
                IdentitySheet(model: model, title: node.name, words: model.trf("El nodo escribirá la versión %s y se reiniciará. No apague la máquina ni el nodo mientras tanto.", checked.version),
                              confirm: model.tr("Actualizar el nodo"), cancel: model.tr("Cancelar"), secondStep: model.twoStep.status?.enabled, onConfirm: { identity in
                    asking = false
                    model.withPhoneLock { model.sendNodeImage(identity) }
                }, onCancel: { asking = false })
            }
        }
    }
}

/// An `https` node whose certificate nobody has confirmed: its fingerprint is shown whole, and it is trusted only after the person says it is the one of the panel of the node.
private struct NodeCertificateSteps: View {
    @ObservedObject var model: AppModel
    let node: UpdateNode
    let flash: NodeFlash
    @State private var asking = false

    private var compare: String { model.tr("Huella que muestra el nodo (SHA-256). Compárela con la que muestra el panel del nodo y confírmela solo si es la misma.") }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.tr("El certificado del nodo aún no está confirmado: compruébelo antes de actualizar.")).font(.caption).foregroundColor(Forge.orange)
            Button(model.tr("Ver el certificado")) { model.readNodeCertificate() }.buttonStyle(.bordered).disabled(flash.busy)
            if let shown = flash.certificate {
                Text(compare).font(.caption).foregroundColor(Forge.dim)
                Text(shown).font(.system(.footnote, design: .monospaced)).foregroundColor(Forge.text).textSelection(.enabled)
                Button(model.tr("Confirmar el certificado")) { asking = true }.buttonStyle(.borderedProminent).disabled(flash.busy)
            }
            if let failure = flash.error { Text(failure).font(.caption).foregroundColor(Forge.orange) }
            Button(model.tr("Cerrar")) { model.chooseNodeUpdate(nil) }.disabled(flash.busy)
        }
        .sheet(isPresented: $asking) {
            if let shown = flash.certificate {
                IdentitySheet(model: model, title: node.name, words: compare + "\n\n" + shown, confirm: model.tr("Confirmar el certificado"), cancel: model.tr("Cancelar"),
                              secondStep: model.twoStep.status?.enabled, onConfirm: { identity in
                    asking = false
                    model.withPhoneLock { model.confirmNodeCertificate(identity) }
                }, onCancel: { asking = false })
            }
        }
    }
}
