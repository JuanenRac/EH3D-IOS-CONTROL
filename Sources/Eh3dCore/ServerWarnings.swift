// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/ServerWarnings.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the sentence of every warning of a job view in the eight languages of the suite (English, Spanish, Italian, German, French, European Portuguese, Chinese, Japanese).
// The table is Resources/warning-codes.json, the file docs/warning-codes.json of EH3D-SERVER copied as it is by tools/sync_settings_contract.py (a list of {code, message: {language: sentence}}, the
// languages named as the server names them: en, es, de, fr, it, ja, zh, pt-PT). A language of the app that is not one of the eight shows the English sentence; a code that a newer server has and this
// table does not is not hidden: the caller shows the code. The same table and the same rules as the Android app (ServerWarnings.kt).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public enum ServerWarnings {
    /// The languages of the app, in the order of the picker, and the name each has in the catalog of the server.
    public static let languages: [String: String] = ["en": "en", "es": "es", "it": "it", "de": "de", "fr": "fr", "pt": "pt-PT", "zh": "zh", "ja": "ja"]

    private final class Store: @unchecked Sendable {
        private let lock = NSLock()
        private var rows: [String: [String: String]] = [:]
        func get() -> [String: [String: String]] { lock.lock(); defer { lock.unlock() }; return rows }
        func set(_ value: [String: [String: String]]) { lock.lock(); defer { lock.unlock() }; rows = value }
    }

    private static let store = Store()

    /// True once a table has been installed.
    public static var loaded: Bool { !store.get().isEmpty }

    /// The table of the JSON text `[{"code": ..., "message": {language: sentence}}]`; an entry with no code or no message is left out.
    public static func parse(_ json: String) throws -> [String: [String: String]] {
        guard let data = json.data(using: .utf8), let list = try JSONSerialization.jsonObject(with: data) as? [Any] else { throw ApiError(status: 0, code: "bad_json", detail: "not a JSON list") }
        var out: [String: [String: String]] = [:]
        for item in list {
            guard let entry = item as? [String: Any], let code = entry["code"] as? String, !code.isEmpty, let message = entry["message"] as? [String: Any] else { continue }
            out[code] = message.compactMapValues { $0 as? String }
        }
        return out
    }

    /// Puts a table in place (the tests do it without a bundle); a text that is not a table throws and leaves the one that was there.
    public static func install(_ json: String) throws { store.set(try parse(json)) }

    /// Loads the table once with `read`; a table that cannot be read leaves the app with the texts it already has.
    public static func ensureLoaded(_ read: () throws -> String) {
        if loaded { return }
        if let text = try? read() { try? install(text) }
    }

    /// The table shipped inside the package.
    public static func bundledText() throws -> String {
        guard let url = Bundle.module.url(forResource: "warning-codes", withExtension: "json") else { throw ApiError(status: 0, code: "missing_table", detail: "warning-codes.json") }
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Loads the table of the package once.
    public static func ensureBundled() { ensureLoaded(bundledText) }

    /// The codes of the table.
    public static func codes() -> Set<String> { Set(store.get().keys) }

    /// The name of a language of the app in the catalog: the language, its main language for a variant (`pt-br` is `pt`), else English.
    public static func catalogLanguage(_ language: String) -> String {
        let main = language.lowercased().split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        return languages[main] ?? "en"
    }

    /// The sentence of a code in the language of the app (English when that language has none), or nil when the table does not have the code.
    public static func text(_ code: String, language: String) -> String? {
        guard let row = store.get()[code] else { return nil }
        for name in [catalogLanguage(language), "en"] {
            if let sentence = row[name], !sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return sentence }
        }
        return nil
    }

    /// The sentence of a code followed by the name it gives in `detail` (the field a rack has that the server does not know), or nil when the table does not have the code.
    public static func line(_ code: String, language: String, detail: String = "") -> String? {
        guard let sentence = text(code, language: language) else { return nil }
        return detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? sentence : "\(sentence) (\(detail))"
    }
}
