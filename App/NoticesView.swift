// =============================================================================
// EH3D-IOS-CONTROL - App/NoticesView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the page of the notices of the server: what happened to the jobs, and marking them as read.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

struct NoticesView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let notices = model.notices
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Avisos")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                if notices.absent { Text(model.tr("Su servidor no ofrece la lista de avisos.")).foregroundColor(Forge.dim) }
                else if notices.loaded && notices.items.isEmpty { Text(model.tr("No hay avisos.")).foregroundColor(Forge.dim) }
                if !notices.unread.isEmpty { Button(model.tr("Marcar todos como leídos")) { model.markNotices(notices.unread) }.buttonStyle(.bordered) }
                ForEach(notices.items, id: \.id) { notice in
                    Card(accent: notice.read ? Forge.dim : Forge.amber) {
                        if !notice.read { Title(model.tr("Sin leer")) }
                        Text(model.tr(noticeSentence(notice.kind, sent: notice.sent))).foregroundColor(notice.read ? Forge.dim : Forge.text)
                        let about = [notice.name, notice.machine].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !about.isEmpty { Text(about).font(.caption).foregroundColor(Forge.dim) }
                        if notice.at > 0 { Text(Date(timeIntervalSince1970: TimeInterval(notice.at)).formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundColor(Forge.dim) }
                        if !notice.read { Button(model.tr("Marcar como leído")) { model.markNotices([notice.id]) } }
                    }
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
