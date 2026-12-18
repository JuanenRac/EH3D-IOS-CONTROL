// =============================================================================
// EH3D-IOS-CONTROL - App/PrinterWordsViews.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - what a printer says in plain words and how its last prints went, inside the card of the printer (read only: nothing is sent to a printer). The words come from the server in the language
// of the app (`GET /printers/{id}/access`); the phone shows them, marks how urgent they are and, only when the person presses the button, reads them aloud with the voice of the phone. It plays no sound by itself.
// A server that does not have the routes yet shows nothing. The Android app has the same card (PrinterWordsScreen.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import AVFoundation
import Eh3dCore

/// How many events of the history the card shows (the server keeps more; the phone asks for 50).
let historyShown = 8

/// The locale of a language of the app for dates and the voice (`pt` is the Portuguese of Portugal).
func printerLocale(_ code: String) -> Locale { Locale(identifier: code == "pt" ? "pt-PT" : code) }

private func urgencyColor(_ urgency: String) -> Color {
    switch urgency {
    case "none": return Forge.green
    case "info": return Forge.dim
    case "urgent": return Forge.danger
    default: return Forge.orange
    }
}

/// The voice of the phone, made when the person first presses the button and let go with the card.
final class PrinterVoice {
    private let synthesizer = AVSpeechSynthesizer()

    func say(_ text: String, language: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language == "pt" ? "pt-PT" : language)
        synthesizer.speak(utterance)
    }

    func close() { synthesizer.stopSpeaking(at: .immediate) }
}

/// The plain words and the last prints of one printer; nothing when the server gave neither.
struct PrinterWordsBlock: View {
    @ObservedObject var model: AppModel
    let words: PrinterWords?
    @State private var voice: PrinterVoice?

    private func urgencyWord(_ urgency: String) -> String {
        switch urgency {
        case "none": return model.tr("Tranquilo")
        case "info": return model.tr("Para su información")
        case "urgent": return model.tr("Urgente")
        default: return model.tr("Necesita atención")
        }
    }

    private func kindWord(_ kind: String) -> String {
        switch kind {
        case "started": return model.tr("Empezó una impresión")
        case "paused": return model.tr("Impresión en pausa")
        case "resumed": return model.tr("La impresión continuó")
        case "finished": return model.tr("Impresión terminada")
        case "failed": return model.tr("La impresión falló")
        case "cancelled": return model.tr("Impresión cancelada")
        case "error": return model.tr("Error de la impresora")
        default: return model.tr("Parada de emergencia de la impresora")
        }
    }

    /// The moment of an event in the date and time of the person's own language.
    private func moment(_ atUnix: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = printerLocale(model.language)
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(atUnix)))
    }

    /// One line of the history: the moment, what happened, the job when it has a name and the codes of the alerts the printer had.
    private func line(_ e: HistoryEvent) -> String {
        let job = e.job.isEmpty ? "" : " (\(e.job))"
        let alerts = e.alerts.isEmpty ? "" : " - " + model.trf("alertas: %s", e.alerts.joined(separator: ", "))
        return "\(moment(e.atUnix)): \(kindWord(e.kind))\(job)\(alerts)"
    }

    var body: some View {
        if let words = words, words.access != nil || words.history != nil {
            VStack(alignment: .leading, spacing: 4) {
                Title(model.tr("En palabras claras"))
                if let access = words.access {
                    Pill(text: urgencyWord(access.urgency), color: urgencyColor(access.urgency))
                    // a large text is asked for by the server when the printer is in an emergency
                    Text(access.summary).font(access.largeText ? .title2 : .body).foregroundColor(Forge.text)
                    ForEach(Array(access.alerts.enumerated()), id: \.offset) { _, alert in
                        Text(alert.plain).font(.caption).foregroundColor(urgencyColor(alert.urgency))
                    }
                    if !access.speak.isEmpty {
                        Button(model.tr("Leer en voz alta")) {
                            let speaker = voice ?? PrinterVoice()
                            voice = speaker
                            speaker.say(access.speak, language: access.lang.isEmpty ? model.language : access.lang)
                        }
                    }
                }
                if let history = words.history {
                    Text(model.tr("Últimas impresiones")).font(.caption2).foregroundColor(Forge.dim)
                    if history.events.isEmpty {
                        Text(model.tr("Todavía no se ha visto empezar ni terminar ninguna impresión.")).font(.caption).foregroundColor(Forge.dim)
                    }
                    ForEach(Array(history.events.prefix(historyShown).enumerated()), id: \.offset) { _, event in
                        Text(line(event)).font(.caption).foregroundColor(Forge.text)
                    }
                }
            }
            .onDisappear { voice?.close() }
        }
    }
}
