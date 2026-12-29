// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/PushNotice.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - notices that arrive with the app closed: what a message of the server can say and when this phone is registered with the server (`POST` and `DELETE /push/devices`). The rules
// have no screen and need no Apple service, so they are tested; the part that talks to Apple and to Firebase is App/Push.swift, which is OFF: it exists only in a build that carries the Firebase
// SDK and the owner's own Firebase project (GoogleService-Info.plist, never in the repository, with the push key of his Apple developer account uploaded to Firebase and never to this repository),
// and even then the person has to switch the notices on (off by default). The Android app has the same file (model/PushEvent.kt). Nothing here was tried on an iPhone or with a push service.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// What a message of the server through the push service can say: one of the known things (a job waits, failed or ended; the certificate of a node changed) and nothing else; the text is written in the app.
public enum PushEvent: Equatable, Sendable { case waiting, failed, finished, nodeCertificate }

/// The event of the `eh3d` field of a message; anything else says nothing.
public func pushEvent(_ word: String?) -> PushEvent? {
    switch word {
    case "waiting": return .waiting
    case "failed": return .failed
    case "finished": return .finished
    case "node_certificate": return .nodeCertificate
    default: return nil
    }
}

/// The event of the user info of a remote notification (`eh3d` is a text); anything else says nothing.
public func pushEvent(userInfo: [AnyHashable: Any]) -> PushEvent? { pushEvent(userInfo["eh3d"] as? String) }

/// The switch of the notices and what it takes for this phone to be registered with the server.
public enum PushNotice {
    /// The key of the switch in the preferences of the app.
    public static let switchKey = "push_enabled"
    /// The notices are off until the person switches them on.
    public static let defaultOn = false

    /// This phone is registered only when the build can do it (it carries the push service), the person switched the notices on and the service gave a token.
    public static func shouldRegister(available: Bool, on: Bool, token: String?) -> Bool {
        available && on && plausible(token)
    }

    /// A token that can be sent to the server: not empty, no spaces or controls and at most 4096 characters.
    public static func plausible(_ token: String?) -> Bool {
        guard let token, !token.isEmpty, token.count <= 4096 else { return false }
        return !token.unicodeScalars.contains { $0.properties.isWhitespace || $0.value < 0x20 || $0.value == 0x7F }
    }

    /// The body of `POST` and `DELETE /push/devices`.
    public static func deviceBody(token: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: ["token": token], options: [.sortedKeys])) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }
}
