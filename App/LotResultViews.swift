// =============================================================================
// EH3D-IOS-CONTROL - App/LotResultViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the page of the results of the production lots, read only: the application, the project, its `.eh3d` file and the lots it holds.
import SwiftUI
import Eh3dCore

struct LotResultsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let lots = model.lots
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Resultados de lote")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(model.tr("Solo lectura: el teléfono no importa ni cambia nada.")).font(.caption).foregroundColor(Forge.dim)
                Text(model.tr("Aplicación que guarda el proyecto")).foregroundColor(Forge.text)
                HStack {
                    ForEach(lotApps, id: \.self) { app in
                        Button(lots.app == app ? "• " + app : app) { model.lotOpenApp(app) }.buttonStyle(.bordered)
                    }
                }
                if let projects = lots.projects {
                    if projects.isEmpty { Text(model.tr("No hay proyectos de esta aplicación en el servidor.")).foregroundColor(Forge.dim) }
                    ForEach(projects, id: \.id) { project in
                        Button(lots.project?.id == project.id ? "• " + project.name : project.name) { model.lotOpenProject(project) }.buttonStyle(.bordered)
                    }
                }
                if let files = lots.files {
                    if files.isEmpty { Text(model.tr("Este proyecto no tiene ficheros .eh3d.")).foregroundColor(Forge.dim) }
                    ForEach(files, id: \.self) { file in
                        Button(lots.file == file ? "• " + file : file) { model.lotOpenFile(file) }.buttonStyle(.bordered)
                    }
                }
                if lots.loading { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                if let failure = lots.error { Text(failure).foregroundColor(Forge.orange) }
                if let results = lots.results {
                    if results.encrypted { Text(model.tr("La rama de producción está cifrada: no se puede leer.")).foregroundColor(Forge.orange) }
                    else if results.lots.isEmpty { Text(model.tr("Este fichero no tiene lotes de producción.")).foregroundColor(Forge.dim) }
                    ForEach(results.lots, id: \.lot) { lot in card(lot) }
                }
            }
            .padding(16)
        }
        .onAppear { if model.lots.projects == nil && !model.lots.loading { model.lotOpenApp(model.lots.app) } }
    }

    private func card(_ lot: LotResult) -> some View {
        Card(accent: lot.failed > 0 || lot.issueCount > 0 ? Forge.orange : Forge.amber) {
            Title(model.trf("Lote %s", lot.lot))
            Text(model.trf("Cantidad pedida: %s · unidades: %s · no superadas: %s", lot.quantity, lot.units, lot.failed)).foregroundColor(Forge.text)
            if !lot.release.isEmpty { Text(model.trf("Versión fabricada: %s", lot.release)).font(.caption).foregroundColor(Forge.dim) }
            if lot.prototype { Text(model.tr("Prototipo")).font(.caption).foregroundColor(Forge.dim) }
            if !lot.failedSerials.isEmpty { Text(model.trf("No superadas: %s", lot.failedSerials.joined(separator: ", "))).font(.caption).foregroundColor(Forge.orange) }
            if lot.issueCount > 0 { Text(model.trf("Incidencias: %s", lot.issueCount)).font(.caption).foregroundColor(Forge.orange) }
            ForEach(Array(lot.issues.enumerated()), id: \.offset) { _, issue in
                Text([issue.code, issue.serial, issue.step, issue.action, issue.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundColor(Forge.dim)
            }
        }
    }
}
