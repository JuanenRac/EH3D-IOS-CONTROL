// =============================================================================
// EH3D-IOS-CONTROL - App/LaserObjectsView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the page of the settings of single objects of a laser job (an operator): the vector job, the objects the server lists (identity, name, layer, strokes, length), the five changes
// a person may make to each one (power, speed, passes, mode, layer), what the rules would refuse before anything is sent and the check of the server. The server only checks for now: nothing is applied
// to a job and nothing is sent to a machine, and the page says so. The same panel as the laser tab of EH3D-STUDIO and the page of the Android app; every text is a row `lo_*` of Studio in the eight languages.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import Eh3dCore

/// The limits of the machine, as the line that goes over the list.
@MainActor func loLimitsLine(_ model: AppModel, _ list: ObjectList) -> String {
    let lim = list.limits
    return model.lo("lo_limits", ["power": LaserObjects.plain(lim.maxPowerPct), "speed": LaserObjects.plain(lim.maxSpeed), "passes": lim.maxPasses, "count": lim.maxOverrides])
}

/// The layers of the job with the power and the speed each gives, as the line that goes over the list.
@MainActor func loLayersLine(_ model: AppModel, _ list: ObjectList) -> String {
    let all = list.layers.map { "\($0.layer) (\(LaserObjects.plain($0.powerPct)) %, \(LaserObjects.plain($0.speed)) mm/min)" }.joined(separator: ", ")
    return model.lo("lo_layers", ["list": all.isEmpty ? "-" : all])
}

/// A choice among a few words: the one that is on is amber.
private struct Chip: View {
    let text: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6)
                .background((on ? Forge.amber : Forge.raised).opacity(on ? 0.22 : 1), in: Capsule())
                .overlay(Capsule().stroke(on ? Forge.amber : Forge.dim.opacity(0.5), lineWidth: 1))
                .foregroundColor(on ? Forge.amber : Forge.text)
        }.buttonStyle(.plain)
    }
}

struct LaserObjectsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let ui = model.laserObjects
        let machine = model.workMachines.first { $0.id == ui.machine }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.lo("lo_title")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                Text(machine.map { $0.name.isEmpty ? ui.machine : $0.name } ?? ui.machine).font(.caption).foregroundColor(Forge.dim)
                Card {
                    Text(model.lo("lo_intro")).font(.caption).foregroundColor(Forge.dim)
                    Title(model.lo("lo_drawing"))
                    TextEditor(text: Binding(get: { model.laserObjects.drawingText }, set: { model.setObjectsDrawing($0) }))
                        .font(.system(.footnote, design: .monospaced)).foregroundColor(Forge.text).scrollContentBackground(.hidden)
                        .frame(minHeight: 150, maxHeight: 260).padding(6).background(Forge.raised, in: RoundedRectangle(cornerRadius: 6))
                        .autocapitalization(.none).disableAutocorrection(true).disabled(ui.busy || !model.canOperate)
                    Text(model.lo("lo_drawing_hint")).font(.caption).foregroundColor(Forge.dim)
                    HStack(spacing: 8) {
                        Button { model.useObjectsExample() } label: { Text(model.lo("lo_example")).frame(maxWidth: .infinity) }.buttonStyle(.bordered).disabled(ui.busy || !model.canOperate)
                        Button { model.listLaserObjects() } label: { Text(model.lo("lo_load")).frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).tint(Forge.amber).disabled(ui.busy || !model.canOperate)
                    }
                    if !ui.problem.isEmpty { Text(ui.problem).foregroundColor(Forge.orange) }
                }
                if let loaded = ui.loaded, let preview = ui.preview {
                    Card {
                        Text(loLimitsLine(model, loaded.list)).font(.caption).foregroundColor(Forge.dim)
                        Text(loLayersLine(model, loaded.list)).font(.caption).foregroundColor(Forge.dim)
                    }
                    ForEach(loaded.list.objects, id: \.id) { o in
                        ObjectCard(model: model, o: o, list: loaded.list, refused: preview.first?.objectId == o.id)
                    }
                    OptionsCard(model: model, list: loaded.list)
                    PreviewCard(model: model, preview: preview, canCheck: ui.canCheck, checked: ui.checked)
                }
            }.padding(16)
        }
    }
}

/// One object of the list: what the server says of it and the five changes. An empty box leaves what the layer says.
private struct ObjectCard: View {
    @ObservedObject var model: AppModel
    let o: LaserObject
    let list: ObjectList
    let refused: Bool

    private func field(_ key: String, _ label: String, _ value: @escaping (ObjectEdit) -> String, whole: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(Forge.dim).lineLimit(1)
            TextField("", text: Binding(get: { value(model.laserObjects.edits[o.id] ?? ObjectEdit()) }, set: { model.editObject(o.id, key, $0) }))
                .textFieldStyle(.roundedBorder).keyboardType(whole ? .numberPad : .numbersAndPunctuation).autocapitalization(.none).disableAutocorrection(true)
        }
    }

    var body: some View {
        let e = model.laserObjects.edits[o.id] ?? ObjectEdit()
        Card(accent: refused ? Forge.orange : Forge.amber) {
            Text(o.name).font(.headline).foregroundColor(Forge.text)
            Text("\(model.lo("lo_col_id")): \(o.id)").font(.caption).foregroundColor(Forge.dim)
            Text("\(model.lo("lo_col_layer")): \(o.layer) · \(model.lo("lo_col_strokes")): \(o.strokes) · \(model.lo("lo_col_length")): \(LaserObjects.plain(o.lengthMm))").font(.caption).foregroundColor(Forge.dim)
            HStack(spacing: 8) {
                field("power", model.lo("lo_col_power")) { $0.power }
                field("speed", model.lo("lo_col_speed")) { $0.speed }
            }
            field("passes", model.lo("lo_col_passes"), { $0.passes }, whole: true)
            Text(model.lo("lo_col_mode")).font(.caption).foregroundColor(Forge.text)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(text: model.lo("lo_same"), on: e.mode.isEmpty) { model.editObject(o.id, "mode", "") }
                    ForEach(LaserObjects.modes, id: \.self) { m in Chip(text: model.lo("lo_mode_\(m)"), on: e.mode == m) { model.editObject(o.id, "mode", m) } }
                }
            }
            Text(model.lo("lo_col_move")).font(.caption).foregroundColor(Forge.text)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(text: model.lo("lo_same"), on: e.layer.isEmpty) { model.editObject(o.id, "layer", "") }
                    ForEach(list.layers, id: \.layer) { l in Chip(text: l.layer, on: e.layer == l.layer) { model.editObject(o.id, "layer", l.layer) } }
                }
            }
        }
    }
}

/// What happens to a value over a limit (only when the machine brings values back) and the most objects with changes (it can only be lowered).
private struct OptionsCard: View {
    @ObservedObject var model: AppModel
    let list: ObjectList

    var body: some View {
        let ui = model.laserObjects
        Card {
            if list.limits.onExcess.contains("clamp") {
                Text(model.lo("lo_on_excess")).foregroundColor(Forge.text)
                HStack(spacing: 8) {
                    Chip(text: model.lo("lo_reject"), on: ui.excess != "clamp") { model.setObjectsExcess("reject") }
                    Chip(text: model.lo("lo_clamp"), on: ui.excess == "clamp") { model.setObjectsExcess("clamp") }
                }
            }
            Text(model.lo("lo_max")).font(.caption2).foregroundColor(Forge.dim)
            TextField(String(list.limits.maxOverrides), text: Binding(get: { model.laserObjects.maxText }, set: { model.setObjectsMax($0) }))
                .textFieldStyle(.roundedBorder).keyboardType(.numberPad)
            Text(model.lo("lo_max_hint")).font(.caption).foregroundColor(Forge.dim)
        }
    }
}

/// What the rules here say before anything is sent, the button that asks the server, and what the server answered (with the sentence that nothing was applied or sent).
private struct PreviewCard: View {
    @ObservedObject var model: AppModel
    let preview: ObjectsPreview
    let canCheck: Bool
    let checked: Checked?

    /// What was brought back to a limit: the object and the rule.
    private func notes(_ list: [(id: String, code: String)]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if !list.isEmpty {
                Text(model.lo("lo_notes")).font(.caption).foregroundColor(Forge.text)
                ForEach(Array(list.enumerated()), id: \.offset) { _, n in Text("\(n.id): \(model.loWhy(n.code))").font(.caption).foregroundColor(Forge.dim) }
            }
        }
    }

    var body: some View {
        Card(accent: preview.first != nil ? Forge.orange : Forge.amber) {
            if let first = preview.first { Text(model.loBad(first)).foregroundColor(Forge.orange) }
            else if preview.overrides.isEmpty { Text(model.lo("lo_preview_none")).foregroundColor(Forge.dim) }
            else { Pill(text: model.lo("lo_preview_ok"), color: Forge.green) }
            notes(preview.notes.map { (id: $0.objectId, code: $0.code) })
            Button { model.checkLaserObjects() } label: { Text(model.lo("lo_check")).frame(maxWidth: .infinity).frame(height: 40) }
                .buttonStyle(.borderedProminent).tint(Forge.amber).disabled(!(canCheck && model.canOrder))
            if let checked {
                Pill(text: model.lo("lo_accepted", ["n": checked.count]), color: Forge.green)
                notes(checked.notes.map { (id: $0.objectId, code: $0.code) })
                if checked.digestMatches == false { Text(model.lo("lo_stale")).foregroundColor(Forge.orange) }
                if !checked.applied || !checked.forwarded { Text(model.lo("lo_not_applied")).font(.caption).foregroundColor(Forge.dim) }
            }
        }
    }
}
