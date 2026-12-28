// =============================================================================
// EH3D-IOS-CONTROL - App/NodeUpdateViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the firmware updates of the drilling nodes on the More page, read only: the registered nodes and, when the person asks, the version one of them runs.
import SwiftUI
import Eh3dCore

struct NodeUpdatesCard: View {
    @ObservedObject var model: AppModel
    let list: NodeUpdateList

    var body: some View {
        Card {
            Title(model.tr("Firmware de los nodos de taladrado"))
            Text(model.tr("Solo lectura: el teléfono no envía ni instala firmware. Se actualiza desde EH3D-STUDIO o en el panel del nodo.")).font(.caption).foregroundColor(Forge.dim)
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
        }
    }
}
