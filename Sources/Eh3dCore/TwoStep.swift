// =============================================================================
// EH3D-IOS-CONTROL - Sources/Eh3dCore/TwoStep.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - two-step sign-in of EH3D-SERVER (an authenticator app, or a one-time recovery code): when the sign-in asks for the code, how a typed code is sent and what the
// routes of the account (`/auth/totp`) answer. Plain logic, the same as the Android app (model/TwoStep.kt). A code is never stored: it is used for one request and dropped.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

/// Whether the person has the second step on and how many recovery codes are left.
public struct TwoStepStatus: Equatable, Sendable {
    public let enabled: Bool
    public let recoveryLeft: Int
    public init(enabled: Bool, recoveryLeft: Int) { self.enabled = enabled; self.recoveryLeft = recoveryLeft }
}

/// A secret that waits for its first code: the text to type in an authenticator app and the `otpauth://` address that opens one.
public struct TwoStepSetup: Equatable, Sendable {
    public let secret: String
    public let uri: String
    public init(secret: String, uri: String) { self.secret = secret; self.uri = uri }
}

/// What the card of two-step sign-in shows. It lives in memory only; a nil `status` hides the card (a server without the routes, or a login that may not use them).
public struct TwoStepState: Equatable, Sendable {
    public var status: TwoStepStatus?
    public var setup: TwoStepSetup?
    public var recovery: [String] = []
    public var message: String?
    public var busy = false
    public init(status: TwoStepStatus? = nil) { self.status = status }
}

public enum TwoStep {
    private static let codeRefusals: Set<String> = ["totp_required", "totp_invalid", "totp_used"]

    /// Whether the sign-in asks for the code after a refusal. `asking` says the code field was already there: then a limit of attempts or a server out of reach keeps it,
    /// and any other refusal (a wrong password) goes back to name and password.
    public static func asksCode(asking: Bool, status: Int, code: String) -> Bool {
        codeRefusals.contains(code) || (asking && (code == "throttled" || status == 429 || status == 0 || status >= 500))
    }

    /// The code as it is sent: the digits an authenticator shows in groups ("123 456") lose their spaces; a recovery code goes as typed, without the ends.
    public static func clean(_ typed: String) -> String {
        let joined = String(typed.filter { !$0.isWhitespace })
        if !joined.isEmpty && joined.allSatisfy({ ("0"..."9").contains($0) }) { return joined }
        return typed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func object(_ text: String) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
    }

    /// The answer of `GET /auth/totp`, or nil when it is not that.
    public static func parseStatus(_ text: String) -> TwoStepStatus? {
        guard let j = object(text), let enabled = j["enabled"] as? Bool else { return nil }
        return TwoStepStatus(enabled: enabled, recoveryLeft: (j["recovery_left"] as? NSNumber)?.intValue ?? 0)
    }

    /// The answer of `POST /auth/totp/setup`, or nil when it is not that. Only an `otpauth://` address is kept: the phone never opens another kind the server might send.
    public static func parseSetup(_ text: String) -> TwoStepSetup? {
        guard let j = object(text), let secret = j["secret"] as? String, !secret.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let uri = (j["uri"] as? String) ?? ""
        return TwoStepSetup(secret: secret, uri: uri.hasPrefix("otpauth://") ? uri : "")
    }

    /// The recovery codes of `enable` and `recovery-codes`, or nil when the answer has none.
    public static func parseRecovery(_ text: String) -> [String]? {
        guard let codes = object(text)?["recovery_codes"] as? [String] else { return nil }
        let kept = codes.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return kept.isEmpty ? nil : kept
    }
}
