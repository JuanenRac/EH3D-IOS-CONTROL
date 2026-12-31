// =============================================================================
// EH3D-IOS-CONTROL - App/MoreView.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the pages of "More": the language, the help, the about page, the version of the app against the newest release on GitHub, and the sign-out. Also the live picture of the camera.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import UIKit
import Eh3dCore

private struct FeedFailure: Error { let text: String }

/// The camera of the drill head: the stream is read as it comes and cut into pictures; a dropped stream is asked for again after 1, 2, 4... seconds (30 at most).
struct MjpegView: View {
    let url: URL
    @ObservedObject var model: AppModel
    /// Turns the plain address into one with a one-use ticket (asked again at every try).
    var resolve: ((URL) async -> URL?)? = nil
    @State private var image: UIImage?
    /// What to tell while no picture has arrived (the same words as the Android app); nil while it is still loading.
    @State private var failure: String?
    /// When the last picture came and whether the stream has ended since: a frozen picture is told with its age.
    @State private var lastFrameMs: Int64 = 0
    @State private var cut = false

    private func millis(_ date: Date = Date()) -> Int64 { Int64(date.timeIntervalSince1970 * 1000) }

    var body: some View {
        ZStack {
            Forge.raised
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else if let failure { Text(failure).font(.caption).foregroundColor(Forge.danger).multilineTextAlignment(.center).padding(6) }
            else { ProgressView().tint(Forge.amber) }
        }
        .overlay(alignment: .bottom) {
            TimelineView(.periodic(from: .now, by: 1)) { time in
                if image != nil, let seconds = stalledVideoS(lastFrameMs: lastFrameMs, nowMs: max(millis(time.date), lastFrameMs), cut: cut) {
                    Text(model.trf("Sin vídeo desde hace %d s", seconds)).font(.caption).foregroundColor(Forge.danger).padding(4).background(Forge.raised)
                }
            }
        }
        .task(id: url) { await run() }
    }

    private func run() async {
        var backoff = Backoff()
        while !Task.isCancelled {
            do {
                var request = URLRequest(url: await resolve?(url) ?? url)
                request.timeoutInterval = 20
                // the camera comes through the server: the same certificate and the same pinned key as every other request
                let (bytes, response) = try await model.cameraSession.bytes(for: request)
                if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 { throw FeedFailure(text: model.trf("El servidor respondió HTTP %s", status)) }
                guard response is HTTPURLResponse else { throw URLError(.badServerResponse) }
                var parser = MjpegFrameParser()
                var chunk = Data()
                for try await byte in bytes {
                    chunk.append(byte)
                    if chunk.count >= 4096 {
                        for frame in parser.feed(chunk) { if let picture = UIImage(data: frame) { image = picture; failure = nil; lastFrameMs = millis(); cut = false; backoff.succeeded() } }
                        chunk.removeAll(keepingCapacity: true)
                    }
                }
            } catch {
                if Task.isCancelled { return }
                if image == nil { failure = (error as? FeedFailure)?.text ?? model.tr("Vídeo no disponible") }
            }
            cut = true
            backoff.failed()
            if image == nil, failure == nil { failure = model.tr("No llegan imágenes") }
            try? await Task.sleep(nanoseconds: UInt64(backoff.delaySeconds * 1_000_000_000))
        }
    }
}

struct MoreView: View {
    @ObservedObject var model: AppModel
    @State private var latest: String?
    @State private var checking = false
    @State private var checkFailed = false

    private var installed: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.1" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(model.tr("Más")).font(.title2.weight(.bold)).foregroundColor(Forge.text).padding(.top, 14)
                Card {
                    Title(model.tr("Sesión"))
                    Text(model.login.map { "\($0.name) · \(roleName($0.role, model.tr))" } ?? "").foregroundColor(Forge.text)
                    Text(model.origin).font(.caption).foregroundColor(Forge.dim)
                    Button(model.tr("Cerrar sesión")) { model.signOut() }.buttonStyle(.bordered)
                    Button(model.tr("Cerrar la sesión en todos los aparatos")) { model.signOut(everywhere: true) }.buttonStyle(.bordered)
                }
                if !model.notices.absent {
                    Card {
                        Button { model.open(.notices) } label: { HStack { Text(model.tr("Avisos")).foregroundColor(Forge.text); Spacer(); Text(model.notices.unread.isEmpty ? "›" : "\(model.notices.unread.count)").foregroundColor(Forge.amber) } }
                    }
                }
                Card {
                    Button { model.open(.lotResults) } label: { HStack { Text(model.tr("Resultados de lote")).foregroundColor(Forge.text); Spacer(); Text("›").foregroundColor(Forge.amber) } }
                    Button { model.open(.revisions) } label: { HStack { Text(model.tr("Revisiones de proyectos")).foregroundColor(Forge.text); Spacer(); Text("›").foregroundColor(Forge.amber) } }
                    Button { model.open(.serverRecords) } label: { HStack { Text(model.tr("Procesos y pruebas de material")).foregroundColor(Forge.text); Spacer(); Text("›").foregroundColor(Forge.amber) } }
                    Button { model.open(.schedules) } label: { HStack { Text(model.tr("Trabajos programados")).foregroundColor(Forge.text); Spacer(); Text("›").foregroundColor(Forge.amber) } }
                }
                TwoStepCard(model: model)
                if !model.sessionList.isEmpty {
                    Card {
                        Title(model.tr("Sesiones abiertas"))
                        ForEach(model.sessionList, id: \.id) { entry in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text([entry.app.isEmpty ? "-" : entry.app, entry.ip].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundColor(Forge.text)
                                    if entry.current { Text(model.tr("Esta sesión")).font(.caption).foregroundColor(Forge.amber) }
                                }
                                Spacer()
                                if !entry.current { Button(model.tr("Cerrar")) { model.closeSession(entry.id) } }
                            }
                        }
                    }
                }
                if model.canAdmin && !model.switches.isEmpty { ServerSwitchesCard(model: model) }
                if model.canAdmin, let list = model.nodeUpdates, list.enabled { NodeUpdatesCard(model: model, list: list) }
                Card {
                    Title(model.tr("Actualización desde GitHub"))
                    Text(model.trf("Versión instalada: %s", installed)).foregroundColor(Forge.text)
                    if checking { Text(model.tr("Buscando…")).foregroundColor(Forge.dim) }
                    else if let latest, SemanticVersion.isNewer(latest, than: installed) {
                        Text(model.trf("Hay una versión nueva: %s", latest)).foregroundColor(Forge.amber)
                        Link(model.tr("Descargar e instalar"), destination: URL(string: "https://github.com/JuanenRac/EH3D-IOS-CONTROL/releases/latest")!)
                    } else if latest != nil { Text(model.tr("Está al día.")).foregroundColor(Forge.green) }
                    else if checkFailed { Text(model.tr("No se ha podido comprobar si hay una versión nueva.")).foregroundColor(Forge.orange) }
                    Button(latest == nil ? model.tr("Buscar actualizaciones") : model.tr("Buscar de nuevo")) { Task { await check() } }.buttonStyle(.bordered).disabled(checking)
                }
                Card {
                    Title(model.tr("Ajustes"))
                    Button { model.open(.languages) } label: { HStack { Text(model.tr("Idioma")).foregroundColor(Forge.text); Spacer(); Text(Translator.languages.first { $0.code == model.language }?.name ?? "").foregroundColor(Forge.amber) } }
                    Button { model.open(.serverSettings) } label: { HStack { Text(SettingsTexts.text("ssc_title", language: model.language)).foregroundColor(Forge.text); Spacer(); Text(model.canAdmin ? "›" : SettingsTexts.text("ssc_readonly_short", language: model.language)).foregroundColor(Forge.amber) } }
                    Button { model.open(.themes) } label: { HStack { Text(model.tr("Tema")).foregroundColor(Forge.text); Spacer(); Text(themeName(model.theme, { model.tr($0) })).foregroundColor(Forge.amber) } }
                    Toggle(model.tr("Mostrar el resumen antes de enviar un trabajo"), isOn: Binding(get: { model.confirmStart }, set: { model.setConfirmStart($0) })).foregroundColor(Forge.text)
                    Text(model.tr("Activado por defecto: qué hace el trabajo, cuánto tarda, hasta dónde llegan los ejes y qué parece mal, con un botón para enviarlo. Desactivado: se envía sin preguntar.")).font(.caption).foregroundColor(Forge.dim)
                    Toggle(model.tr("Pedir el desbloqueo del móvil (huella, cara o PIN) antes de quitar un bloqueo de parada, mover a mano, probar el láser, cambiar ajustes de seguridad y las órdenes Bambu"), isOn: Binding(get: { model.askPhoneLock }, set: { model.setAskPhoneLock($0) })).foregroundColor(Forge.text)
                    Text(model.tr("Activado por defecto. Parar nunca pide desbloqueo. Desactivarlo también lo pide.")).font(.caption).foregroundColor(Forge.dim)
                    if !PhoneUnlock.deviceSecure { Text(model.tr("Este móvil no tiene bloqueo de pantalla: en lugar del desbloqueo solo se pide confirmar en la pantalla. Se recomienda poner uno en los ajustes del móvil.")).font(.caption).foregroundColor(Forge.orange) }
                    Toggle(model.tr("Mostrar los detalles en los avisos"), isOn: Binding(get: { model.noticeDetails }, set: { model.setNoticeDetails($0) })).foregroundColor(Forge.text)
                    Text(model.tr("Apagado por defecto: los avisos solo dicen que una máquina necesita atención, también con el móvil desbloqueado; los detalles se ven en la app.")).font(.caption).foregroundColor(Forge.dim)
                    Button(model.tr("Avisos")) { model.requestNotices() }.buttonStyle(.bordered)
                }
                PairingCard(model: model)
                HoldSettingsCard(model: model)
                Card {
                    Title(model.tr("Conexión con el servidor"))
                    HStack {
                        Text(model.trf("Tiempo de espera de cada intento: %d s", model.connection.timeoutS)).foregroundColor(Forge.text)
                        Spacer()
                        Button("-") { model.chooseTimeout(model.connection.timeoutS - 5) }.buttonStyle(.bordered)
                        Button("+") { model.chooseTimeout(model.connection.timeoutS + 5) }.buttonStyle(.bordered)
                    }
                    HStack {
                        Text(model.trf("Reintentos tras un fallo de red: %d", model.connection.retries)).foregroundColor(Forge.text)
                        Spacer()
                        Button("-") { model.chooseRetries(model.connection.retries - 1) }.buttonStyle(.bordered)
                        Button("+") { model.chooseRetries(model.connection.retries + 1) }.buttonStyle(.bordered)
                    }
                    if Push.available {
                        Toggle(model.tr("Avisos aunque la app esté cerrada (Firebase)"), isOn: Binding(get: { model.push }, set: { model.choosePush($0) })).foregroundColor(Forge.text)
                        Text(model.tr("Apagado por defecto. El servidor envía a través de Google solo qué ha pasado, sin nombres; hay que activarlo también en el servidor.")).font(.caption).foregroundColor(Forge.dim)
                    }
                    Toggle(model.tr("Buscar el servidor en la red local (mDNS)"), isOn: Binding(get: { model.connection.mdns }, set: { model.chooseMdns($0) })).foregroundColor(Forge.text)
                    Text(model.tr("Apagado por defecto. Lo que se encuentra solo se propone: nunca se conecta solo, y cualquier aparato de la red puede responder.")).font(.caption).foregroundColor(Forge.dim)
                }
                Card {
                    Button { model.open(.attachments) } label: { Text(model.tr("Adjuntos de un archivo .eh3d")).foregroundColor(Forge.text) }
                    Button { model.open(.help) } label: { Text(model.tr("Ayuda")).foregroundColor(Forge.text) }
                    Button { model.open(.about) } label: { Text(model.tr("Acerca de")).foregroundColor(Forge.text) }
                }
            }.padding(.horizontal, 16)
        }
        .onAppear { model.loadNotices(); model.loadSessions(); model.loadSwitches(); model.loadNodeUpdates(); model.loadTwoStep() }
    }

    /// Looks at the newest release of this project on GitHub (public, no sign-in); iPhones cannot be updated from outside the store, so the app only tells and links to it.
    private func check() async {
        checking = true; defer { checking = false }
        guard let url = URL(string: "https://api.github.com/repos/JuanenRac/EH3D-IOS-CONTROL/releases/latest") else { return }
        var r = URLRequest(url: url); r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept"); r.setValue("EH3D-IOS-CONTROL/\(installed)", forHTTPHeaderField: "User-Agent")
        if let (data, _) = try? await URLSession.shared.data(for: r), let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let tag = j["tag_name"] as? String { latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag; checkFailed = false }
        else { latest = nil; checkFailed = true }
    }
}

struct LanguageView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        // the list scrolls on a small phone screen.
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Idioma")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                ForEach(Translator.languages, id: \.code) { l in
                    Button { model.choose(language: l.code) } label: { HStack { Image(systemName: model.language == l.code ? "largecircle.fill.circle" : "circle").foregroundColor(Forge.amber); Text(l.name).foregroundColor(Forge.text); Spacer() } }.padding(.vertical, 4)
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ThemeView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Button("‹ " + model.tr("Volver")) { model.back() }
                Text(model.tr("Tema")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
                ForEach(ThemeId.allCases, id: \.self) { theme in
                    Button { model.choose(theme: theme) } label: { HStack { Image(systemName: model.theme == theme ? "largecircle.fill.circle" : "circle").foregroundColor(Forge.amber); Text(themeName(theme, { model.tr($0) })).foregroundColor(Forge.text); Spacer() } }.padding(.vertical, 4)
                }
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct HelpView: View {
    @ObservedObject var model: AppModel
    @State private var topic = 0
    var body: some View {
        let topics: [(String, String)] = [
            (model.tr("Empezar"), model.tr("Escriba la dirección del servidor EH3D-SERVER (la de su red, por ejemplo la de la CM5) y el puerto 18200, y pulse Conectar. Si el servidor aún no tiene usuarios, la app pide el código de alta que aparece en su consola y crea el primer administrador. Después inicie sesión.")),
            (model.tr("Máquinas"), model.tr("La pantalla Máquinas muestra cada máquina del taller: libre, trabajando o esperando al operario, con el progreso del trabajo y lo que queda. Pulse una máquina para seguirla en tiempo real.")),
            (model.tr("Parada de emergencia"), model.tr("El botón rojo para la máquina: se cancela su trabajo, el husillo y los motores se apagan. Pide una segunda pulsación para evitar paradas accidentales. Puede pararla cualquier usuario que haya entrado, también el que solo puede ver. La app da una parada por confirmada solo cuando el servidor lo dice. No sustituye a la seta de emergencia física de la máquina.")),
            (model.tr("Visor 2D y 3D"), model.tr("Muestra la placa, los agujeros (un anillo hasta que se taladran, rellenos después) y las trayectorias (tenues hasta que se cortan). El anillo verde marca dónde está el cabezal; es una estimación a partir de los pasos hechos que informa el servidor. En 3D, arrastre para girar y toque dos veces para volver.")),
            (model.tr("Cabezal y cámara"), model.tr("Si la máquina tiene un nodo de cabezal (EH3D-NODE-BUNGARD-AUX) verá su cámara, las vueltas y la temperatura del husillo y la salida de protección, y podrá medir la altura de la mesa con el láser.")),
            (model.tr("Trabajos"), model.tr("La pestaña Trabajos lista los trabajos del servidor. Un trabajo nunca arranca solo y desde el móvil no se inicia, no se reanuda ni se confirma: eso se hace en Studio o en el panel de la máquina. Desde el móvil puede pausarlo, pararlo, cancelarlo y borrarlo.")),
            (model.tr("Preparar un trabajo"), model.tr("En una máquina libre pulse Preparar trabajo. Elija qué se hace (taladrado, fresado, ambos o un programa de G-code) y el archivo del teléfono; el servidor lo planea y la app muestra las herramientas con su recuento. Apague las que no quiera hacer, o pulse Empezar aquí en una herramienta para omitir las anteriores en el orden del trabajo. Pulse Enviar retenido: el trabajo (con Ambos, los dos) queda retenido en la cola y se inicia en Studio o en el panel de la máquina. Un programa de G-code que falló o se paró se puede continuar desde su línea y el trabajo nuevo también queda retenido; al reanudarlo allí, la máquina vuelve sola al punto donde se paró y arranca el husillo si el programa lo tenía encendido; el refrigerante solo vuelve si activa esa opción.")),
            (model.tr("Impresoras 3D"), model.tr("La página de inicio muestra, solo para leer, las impresoras 3D que vigila el servidor: estado, temperaturas, progreso, tiempo restante, capa y alertas. Lo que una impresora no dice aparece como desconocido. Desde el teléfono no se les puede enviar nada. Si el servidor tiene la lista apagada, no aparece nada.")),
            (model.tr("Adjuntos"), model.tr("En Más, Adjuntos de un archivo .eh3d: elija un proyecto guardado en el teléfono y verá sus hojas de datos, manuales y demás archivos. Los textos y las imágenes se ven dentro de la app; de lo demás se guarda una copia, y la app pregunta antes si puede ser peligroso. No se ejecuta nada y no se usa el servidor.")),
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Button("‹ " + model.tr("Volver")) { model.back() }
            Text(model.tr("Ayuda")).font(.title2.weight(.bold)).foregroundColor(Forge.text)
            ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(topics.indices, id: \.self) { i in Button(topics[i].0) { topic = i }.buttonStyle(.bordered).tint(topic == i ? Forge.amber : Forge.dim) } } }
            Card { Title(topics[topic].0); Text(topics[topic].1).foregroundColor(Forge.text) }
            Spacer()
        }.padding(16)
    }
}

struct AboutView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button("‹ " + model.tr("Volver")) { model.back() }
            Card {
                Text("EH3D").font(.largeTitle.weight(.bold)).foregroundColor(Forge.amber)
                Text(model.tr("Control de máquinas")).foregroundColor(Forge.text)
                Text(model.trf("Versión %s", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.1")).foregroundColor(Forge.dim)
                Text(model.tr("Vigila y para las máquinas Bungard del taller a través de EH3D-SERVER. Es independiente: no está hecha, avalada ni respaldada por Bungard Elektronik.")).font(.caption).foregroundColor(Forge.dim)
                Text("JuanenRac · Electro Hobby 3D · GPL-3.0-or-later").font(.caption).foregroundColor(Forge.dim)
                Text("github.com/JuanenRac/EH3D-IOS-CONTROL").font(.caption).foregroundColor(Forge.amber)
            }
            Spacer()
        }.padding(16)
    }
}
