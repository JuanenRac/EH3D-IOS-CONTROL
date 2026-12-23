// EH3D-IOS-CONTROL - the phone's own unlock before what releases, moves by hand, test-fires, loosens safety or orders a Bambu printer: the passcode of the iPhone, or Face ID / Touch ID when the
// person uses them (`deviceOwnerAuthentication` lets the system choose; the passcode is always offered). A phone with no passcode is asked to confirm instead (see `PhoneLock`).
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

    /// Calls `done(.run)` when nothing is to be asked or after the unlock, `done(.ask)` when the person cancelled or the unlock failed and `done(.confirm)` when the phone has no passcode.
    /// `done` runs on the main actor.
    static func ask(enabled: Bool, reason: String, done: @escaping @MainActor (LockGate) -> Void) {
        let gate = PhoneLock.gate(enabled: enabled, deviceSecure: deviceSecure)
        guard gate == .ask else { Task { @MainActor in done(gate) }; return }
        let context = LAContext()
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            Task { @MainActor in done(ok ? .run : .ask) }
        }
    }
}
