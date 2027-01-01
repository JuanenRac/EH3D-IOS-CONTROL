// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/SessionVault.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - keeps the session token of the server between launches, so the app opens already signed in, only if the person ticks "remember me" (off by default).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
//
// What is kept is the session token the server handed out, with its own expiry (30 days from the sign-in); never the user or the password, which are typed each time. An expired token is dropped
// without being used, signing out ends the session at the server (it is revoked) and forgets the token here, and the user and the password that an earlier version could keep are deleted by
// `purgeLegacy`. Everything secret lives in the Keychain of the phone, which cannot be taken out of it. By default it is readable after the first unlocking of the phone since it started (so that the app can work after a restart); with the optional switch (off by
// default, with a visible warning) it is readable only while the phone is unlocked.
import Foundation

public enum SecretRead: Equatable, Sendable {
    case value(String)
    case absent
    /// There is something, but the phone is locked and cannot give it now: it is left alone, not taken for lost.
    case locked
}

/// Where the secrets are kept (the Keychain in the app, a dictionary in a test).
public protocol SecretStore: AnyObject {
    func read(_ key: String) -> SecretRead
    /// `tiedToUnlock` chooses the accessibility class of the item: only while the phone is unlocked, or after the first unlocking. False when it could not be kept.
    @discardableResult
    func write(_ key: String, _ value: String, tiedToUnlock: Bool) -> Bool
    func remove(_ key: String)
}

public final class MemorySecrets: SecretStore {
    public var items: [String: (value: String, tied: Bool)] = [:]
    public var phoneLocked = false
    /// A Keychain that refuses to keep anything, for a test.
    public var refusesWrites = false
    public init() {}
    public func read(_ key: String) -> SecretRead {
        guard let item = items[key] else { return .absent }
        return item.tied && phoneLocked ? .locked : .value(item.value)
    }
    @discardableResult
    public func write(_ key: String, _ value: String, tiedToUnlock: Bool) -> Bool {
        if refusesWrites { return false }
        items[key] = (value, tiedToUnlock)
        return true
    }
    public func remove(_ key: String) { items[key] = nil }
}

/// How long a remembered session is kept: 30 days.
public let sessionTimeToLive: TimeInterval = 30 * 24 * 60 * 60

public final class SessionVault {
    private let secrets: SecretStore
    private let prefs: KeyValueStore
    public init(secrets: SecretStore, prefs: KeyValueStore) { self.secrets = secrets; self.prefs = prefs }

    /// Option of the person, off by default: the secrets are readable only while the phone is unlocked.
    public var tiedToUnlock: Bool { prefs.get("vault_tied") == "1" }

    /// Turns the option on or off and moves what is kept to the other accessibility class. Returns false when something could not be moved because the phone is locked.
    @discardableResult
    public func setTiedToUnlock(_ on: Bool) -> Bool {
        var moved = true
        for key in [Self.cookieKey] {
            switch secrets.read(key) {
            case .value(let text): if !secrets.write(key, text, tiedToUnlock: on) { moved = false }
            case .locked: moved = false
            case .absent: break
            }
        }
        if moved { prefs.put("vault_tied", on ? "1" : "0") }
        return moved
    }

    /// False while the secrets cannot be read for a reason that will pass (tied to the unlocking, and the phone is locked).
    public func readable() -> Bool {
        return secrets.read(Self.cookieKey) != .locked
    }

    static let cookieKey = "session_cookie"
    /// The key under which an earlier version kept the user and the password of "remember me".
    static let legacyLoginKey = "remembered_login"

    /// Keeps the session of `origin` until `sessionTimeToLive` after `now`; replaces whatever was kept. A value with the separator in it is not kept.
    /// False when it was not kept.
    @discardableResult
    public func saveSession(_ cookie: SessionCookie, origin: String, now: Date = Date()) -> Bool {
        guard !cookie.name.isEmpty, !cookie.value.isEmpty, ![origin, cookie.name, cookie.value].contains(where: { $0.contains(Self.separator) }) else { return false }
        let expires = Int64(now.timeIntervalSince1970 + sessionTimeToLive)
        return secrets.write(Self.cookieKey, Self.join([origin, cookie.name, cookie.value, String(expires)]), tiedToUnlock: tiedToUnlock)
    }

    /// The kept session, for that origin only; nil when there is none, when it belongs to another server, when the phone is locked (see `readable`), or when it has expired
    /// (an expired one, one made before the expiry existed and one that is damaged are dropped).
    public func loadSession(origin: String, now: Date = Date()) -> SessionCookie? {
        guard case .value(let text) = secrets.read(Self.cookieKey) else { return nil }
        let parts = Self.split(text)
        guard parts.count == 4, let expires = Int64(parts[3]), now.timeIntervalSince1970 < Double(expires) else { secrets.remove(Self.cookieKey); return nil }
        guard parts[0] == origin else { return nil }
        return SessionCookie(name: parts[1], value: parts[2])
    }

    public func dropSession() { secrets.remove(Self.cookieKey) }

    /// Deletes what the earlier "remember me" kept (the user and the password); true when there was something.
    @discardableResult
    public func purgeLegacy() -> Bool {
        let had = secrets.read(Self.legacyLoginKey) != .absent
        secrets.remove(Self.legacyLoginKey)
        return had
    }

    /// The Keychain survives an uninstall and the preferences do not, so a reinstalled app could find the session of the earlier one. The first time this runs a marker is kept in the
    /// preferences; when that happens on an app with no other saved setting (`hasOtherSettings` false: nothing was ever connected) the session is forgotten. An app that is being
    /// updated has its settings and keeps its session. True when the Keychain was cleaned.
    @discardableResult
    public func forgetIfReinstalled(hasOtherSettings: Bool) -> Bool {
        if prefs.get("install_marker") == "1" { return false }
        prefs.put("install_marker", "1")
        if hasOtherSettings { return false }
        forgetAll()
        return true
    }

    /// The way out of a locked app: forgets the session. The server and its alarms are not touched.
    public func forgetAll() { dropSession(); purgeLegacy() }

    // the four pieces are kept as one text with a separator that cannot be in any of them (a unit separator)
    private static let separator = "\u{1F}"
    private static func join(_ parts: [String]) -> String { parts.map { $0.replacingOccurrences(of: separator, with: "") }.joined(separator: separator) }
    private static func split(_ text: String) -> [String] { text.components(separatedBy: separator) }
}
