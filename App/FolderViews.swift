// =============================================================================
// EH3D-IOS-CONTROL - App/FolderViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the project files (.eh3d) that the server finds in its own folder and their branches, on the home page, read only: nothing is written and nothing is asked until the person
// presses the button (the server reads its folder each time). A server whose folder is not set (the default) says so with the sentence of its refusal. A file the server could not read is a line with
// its code and does not hide the others; the notes of a branch are said in the language of the app and a code the app does not know is shown as it is. No path of the disk is shown: the server gives
// none. The Android app has the same card (FolderScreens.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// The part of the home page for the project files of the folder of the server.
struct FolderSection: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let folder = model.folder
        Card {
            Title(model.tr("Ficheros de proyecto de la carpeta del servidor"))
            Text(model.tr("Solo lectura: los ficheros .eh3d que el servidor encuentra en su carpeta, con sus ramas. La ruta del disco nunca se muestra.")).font(.caption).foregroundColor(Forge.dim)
            Button(folder.view == .idle ? model.tr("Ver los ficheros de proyecto") : model.tr("Volver a leer la carpeta")) { model.readFolder() }
            switch folder.view {
            case .idle:
                EmptyView()
            case .off, .failed:
                Text(folder.message).font(.caption).foregroundColor(folder.view == .off ? Forge.dim : Forge.orange)
            case .listed:
                if folder.projects.isEmpty { Text(model.tr("La carpeta no tiene ficheros de proyecto.")).foregroundColor(Forge.dim) }
                if folder.truncated {
                    Text(model.tr("La carpeta tiene más ficheros de los que se listan: solo se muestran los 500 primeros por nombre.")).font(.caption).foregroundColor(Forge.dim)
                }
            }
        }
        if folder.view == .listed {
            ForEach(folder.projects, id: \.file) { p in FolderProjectCard(model: model, p: p, fresh: folder.fresh[p.id]) }
        }
    }
}

struct FolderProjectCard: View {
    @ObservedObject var model: AppModel
    let p: FolderProject
    let fresh: [FolderBranch]?

    var body: some View {
        let broken = p.errorCode != nil
        Card(accent: broken ? Forge.orange : Forge.amber) {
            Text(broken ? p.file : (p.name.isEmpty ? p.id : p.name)).font(.headline).foregroundColor(Forge.text)
            if !broken { Text(p.file).font(.caption).foregroundColor(Forge.dim) }
            if let code = p.errorCode { Text(model.trf("No se puede leer (%s)", code)).font(.caption).foregroundColor(Forge.orange) }
            if !broken {
                ForEach(Array(p.warnings.enumerated()), id: \.offset) { _, w in
                    Text(folderCodeWord(w, { model.tr($0) })).font(.caption).foregroundColor(Forge.orange)
                }
                let branches = fresh ?? p.branches
                if branches.isEmpty { Text(model.tr("Este proyecto no tiene ramas.")).font(.caption).foregroundColor(Forge.dim) }
                ForEach(Array(branches.enumerated()), id: \.offset) { _, b in
                    Text(folderBranchLine(b, { model.tr($0) })).font(.caption).foregroundColor(Forge.text)
                }
                if !p.id.isEmpty { Button(model.tr("Volver a leer las ramas")) { model.readFolderBranches(p) } }
            }
        }
    }
}
