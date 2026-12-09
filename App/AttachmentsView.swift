// =============================================================================
// EH3D-IOS-CONTROL - App/AttachmentsView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the attachments of an `.eh3d` file of the phone: the list, text and pictures shown inside, a copy saved of anything else. The file stays on the phone and the server is not
// asked. Nothing is run, a link is only written out, and saving a program, a script, a page, an archive or an unknown file asks first. The rules are in Sources/Eh3dCore/Attachments.swift.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import Eh3dCore

/// What is being looked at: a text cut in blocks or a picture.
private struct Shown {
    let name: String
    var blocks: [String] = []
    var picture: CGImage?
}

/// What went wrong, said in the language of the app.
private enum Trouble { case notProject, unsupported, damaged, tooLarge, noView, unreadable, notSaved }

private func trouble(of error: Error, else other: Trouble) -> Trouble {
    switch error as? Eh3dProblem {
    case .notProject: return .notProject
    case .unsupported: return .unsupported
    case .damaged: return .damaged
    case .tooLarge: return .tooLarge
    case nil: return other
    }
}

/// A picture told by its first bytes, made small enough for the screen while it is read; nil for anything else.
private func smallPicture(_ data: Data) -> CGImage? {
    guard Attachments.pictureType(data) != nil, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2048]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
}

struct AttachmentsView: View {
    @ObservedObject var model: AppModel
    @State private var project: Eh3dProject?
    @State private var problem: Trouble?
    @State private var shown: Shown?
    @State private var busy = false
    @State private var saved = false
    @State private var choosing = false
    /// The attachment that waits for the answer of the person before it is saved.
    @State private var asking: Attachment?
    /// A copy already checked against its hash, waiting for the place where it goes.
    @State private var ready: URL?
    @State private var moving = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                Button("‹ " + model.tr("Volver")) { if shown != nil { shown = nil } else { model.back() } }
                Text(model.tr("Adjuntos de un archivo .eh3d")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                if busy { Text(model.tr("Leyendo…")).foregroundColor(Forge.amber) }
                if let problem { Text(text(problem)).foregroundColor(Forge.danger) }
                if saved { Text(model.tr("Copia guardada.")).foregroundColor(Forge.green) }
                if let shown {
                    Text(verbatim: shown.name).font(.headline).foregroundColor(Forge.amber)
                    if let picture = shown.picture { Image(decorative: picture, scale: 1).resizable().scaledToFit() }
                    ForEach(shown.blocks.indices, id: \.self) { i in Text(verbatim: shown.blocks[i]).font(.caption).foregroundColor(Forge.text) }
                } else {
                    chooser
                    if let project {
                        if project.attachments.isEmpty { Text(model.tr("Este proyecto no tiene adjuntos.")).foregroundColor(Forge.dim) }
                        ForEach(project.attachments, id: \.sha256) { card($0) }
                    }
                }
            }.padding(16)
        }
        .fileMover(isPresented: $moving, file: ready) { result in
            switch result {
            case .success: saved = true
            case .failure: problem = .notSaved
            }
            dropCopy()
        }
        .alert(asking?.name ?? "", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }), presenting: asking) { a in
            Button(model.tr("Guardar de todos modos"), role: .destructive) { prepare(a) }
            Button(model.tr("Cancelar"), role: .cancel) {}
        } message: { _ in
            Text(model.tr("Este adjunto puede ser peligroso (un programa, una página, un archivo comprimido o de una clase desconocida). Guarde la copia solo si sabe de dónde viene."))
        }
        .onDisappear { dropCopy() }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.tr("Elija un archivo .eh3d guardado en el teléfono para ver lo que lleva adjunto. No se envía a ningún sitio ni se ejecuta nada: se muestran los textos y las imágenes, y de lo demás se puede guardar una copia.")).font(.caption).foregroundColor(Forge.dim)
            Button(model.tr("Elegir el archivo .eh3d")) { choosing = true }.buttonStyle(.borderedProminent).disabled(busy)
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.data]) { result in
            switch result {
            case .success(let url): open(url)
            case .failure: problem = .unreadable
            }
        }
    }

    private func card(_ a: Attachment) -> some View {
        Card {
            Text(verbatim: a.name).foregroundColor(Forge.text)
            Text(verbatim: ([a.kind, Attachments.sizeText(a.size)] + a.components).joined(separator: " · ")).font(.caption).foregroundColor(Forge.dim)
            if a.asks { Pill(text: model.tr("Puede ser peligroso"), color: Forge.danger) }
            if let url = a.url {
                Text(model.tr("No está dentro del archivo; está en:")).font(.caption).foregroundColor(Forge.dim)
                Text(verbatim: url).font(.caption).foregroundColor(Forge.text)
            } else {
                HStack(spacing: 8) {
                    if Attachments.view(of: a) != .nothing { Button(model.tr("Ver")) { show(a) }.buttonStyle(.bordered).disabled(busy) }
                    Button(model.tr("Guardar copia")) { if a.asks { asking = a } else { prepare(a) } }.buttonStyle(.bordered).disabled(busy)
                }
            }
        }
    }

    private func text(_ trouble: Trouble) -> String {
        switch trouble {
        case .notProject: return model.tr("Esto no es un proyecto .eh3d.")
        case .unsupported: return model.tr("Este proyecto usa un formato que esta app no sabe leer.")
        case .damaged: return model.tr("El archivo está dañado o su contenido no coincide con su registro.")
        case .tooLarge: return model.tr("Demasiado grande para el teléfono.")
        case .noView: return model.tr("La app no puede mostrar esa imagen; guarde una copia.")
        case .unreadable: return model.tr("No se pudo leer el archivo.")
        case .notSaved: return model.tr("No se pudo guardar la copia.")
        }
    }

    private func start() {
        busy = true
        problem = nil
        saved = false
    }

    private func open(_ url: URL) {
        start()
        project = nil
        shown = nil
        Task {
            do { project = try await Task.detached { try Attachments.open(try FileSource(url: url)) }.value }
            catch { problem = trouble(of: error, else: .unreadable) }
            busy = false
        }
    }

    private func show(_ a: Attachment) {
        guard let project else { return }
        start()
        Task {
            do {
                let result = try await Task.detached { () -> Shown? in
                    if Attachments.view(of: a) == .text {
                        let data = try Attachments.read(project, a, most: Attachments.maxText)
                        return Shown(name: a.name, blocks: Attachments.textBlocks(String(decoding: data, as: UTF8.self)))
                    }
                    let data = try Attachments.read(project, a, most: Attachments.maxImage)
                    return smallPicture(data).map { Shown(name: a.name, picture: $0) }
                }.value
                if let result { shown = result } else { problem = .noView }
            } catch { problem = trouble(of: error, else: .unreadable) }
            busy = false
        }
    }

    /// The copy is made and checked inside the app first, so a damaged attachment never reaches the place the person chooses.
    private func prepare(_ a: Attachment) {
        guard let project else { return }
        start()
        dropCopy()
        Task {
            do {
                ready = try await Task.detached { try Attachments.checkedCopy(project, a, in: FileManager.default.temporaryDirectory) }.value
                moving = true
            } catch { problem = trouble(of: error, else: .notSaved) }
            busy = false
        }
    }

    private func dropCopy() {
        if let ready { try? FileManager.default.removeItem(at: ready.deletingLastPathComponent()) }
        ready = nil
    }
}
