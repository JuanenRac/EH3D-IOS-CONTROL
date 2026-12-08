// EH3D-IOS-CONTROL - the phone's own unlock before Resume, Confirm and the orders to a Bambu printer: the passcode of the iPhone, or Face ID / Touch ID when the person uses them
// (`deviceOwnerAuthentication` lets the system choose; the passcode is always offered). A phone with no passcode has nothing to ask and the order goes on.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import Foundation
import LocalAuthentication
import Eh3dCore

enum PhoneUnlock {
    /// Whether the phone has a passcode (so there is something to ask).
    static var deviceSecure: Bool {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    /// Calls `done(true)` after the unlock when the switch asks for it and the phone has a passcode, at once when nothing is to be asked, and `done(false)` when the person cancelled
    /// or the unlock failed. `done` runs on the main actor.
    static func ask(enabled: Bool, reason: String, done: @escaping @MainActor (Bool) -> Void) {
        guard PhoneLock.needed(enabled: enabled, deviceSecure: deviceSecure) else { Task { @MainActor in done(true) }; return }
        let context = LAContext()
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            Task { @MainActor in done(ok) }
        }
    }
}
