// =============================================================================
// EH3D-IOS-CONTROL - App/Eh3dApp.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - the app: one window with the model of the app and the Forge theme.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import SwiftUI
import UserNotifications

/// Shows the notices of the app also while it is on screen.
final class ForegroundNotices: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundNotices()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}

@main
struct Eh3dApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    // the push service exists only in a build that carries the Firebase SDK (see Push.swift); without it nothing here is compiled
    #if canImport(FirebaseCore) && canImport(FirebaseMessaging) && canImport(UIKit)
    @UIApplicationDelegateAdaptor(PushDelegate.self) private var pushDelegate
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .onAppear { model.requestNotices() }
                .onReceive(NotificationCenter.default.publisher(for: .eh3dPushTokenChanged)) { _ in model.registerForPush() }
                .onChange(of: scenePhase) { phase in model.setVisible(phase == .active); if phase == .background { model.lockAllHands() } }
        }
    }
}
