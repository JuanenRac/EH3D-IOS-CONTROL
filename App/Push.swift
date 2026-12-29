// =============================================================================
// EH3D-IOS-CONTROL - App/Push.swift
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// =============================================================================
// EH3D-IOS-CONTROL - notices that arrive with the app closed, through Firebase Cloud Messaging (which hands them to Apple's push service): OFF.
// This file is a no-op (`Push.available` is false and the switch of the More page is not shown) in every build that does not carry the Firebase SDK. To turn it on, and only the owner does:
//   1. add the Firebase packages (FirebaseCore and FirebaseMessaging) to the app target in project.yml;
//   2. put his own GoogleService-Info.plist in the app target (it is never in the repository);
//   3. upload the push key (.p8) of his Apple developer account to his Firebase project (it is never in the repository, and this app never reads it);
//   4. add the push notifications capability (the `aps-environment` entitlement), which needs the paid account.
// Even then the notices stay off until the person switches them on, and the server must have `push_enabled` on. A message says which of the known things happened and nothing else (see PushNotice.swift);
// the text is written here. Not compiled and not tried on an iPhone or with a push service. The Android app does the same in Push.kt.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import Eh3dCore

#if canImport(FirebaseCore) && canImport(FirebaseMessaging) && canImport(UIKit)
import UIKit
import UserNotifications
import FirebaseCore
import FirebaseMessaging

enum Push {
    static let available = true

    /// Asks Firebase for the token of this phone and hands it over; nothing happens when Firebase cannot be reached.
    static func withToken(_ use: @escaping (String) -> Void) {
        Messaging.messaging().isAutoInitEnabled = true
        Messaging.messaging().token { token, _ in if let token { use(token) } }
    }

    /// Stops Firebase from keeping a token for this phone.
    static func stop() {
        Messaging.messaging().isAutoInitEnabled = false
        Messaging.messaging().deleteToken { _ in }
    }
}

/// Starts Firebase and receives the notices; the app uses it only when the push service is in the build.
final class PushDelegate: NSObject, UIApplicationDelegate, MessagingDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        Messaging.messaging().delegate = self
        Messaging.messaging().isAutoInitEnabled = false
        UNUserNotificationCenter.current().delegate = self
        if PushNotice.defaultOn || Self.switchedOn() { application.registerForRemoteNotifications() }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
    }

    /// The notice that comes while the app is in sight is shown as a banner too, and only if the switch is on.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(Self.switchedOn() && pushEvent(userInfo: notification.request.content.userInfo) != nil ? [.banner, .sound] : [])
    }

    /// Firebase changed the token: the server learns the new one when the notices are on; without a session it learns it at the next sign-in.
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard Self.switchedOn(), PushNotice.shouldRegister(available: true, on: true, token: fcmToken) else { return }
        NotificationCenter.default.post(name: .eh3dPushTokenChanged, object: nil)
    }

    private static func switchedOn() -> Bool { PreferencesStore().get(PushNotice.switchKey) == "1" }
}

#else

/// The build has no push service: the notices are not there.
enum Push {
    static let available = false
    static func withToken(_ use: @escaping (String) -> Void) {}
    static func stop() {}
}

#endif

extension Notification.Name {
    /// Firebase gave this phone a new token: the model tells the server when the notices are on.
    static let eh3dPushTokenChanged = Notification.Name("eh3d.push.token.changed")
}

/// The words of what a notice says, in the language of the person.
func pushText(_ event: PushEvent, _ tr: (String) -> String) -> String {
    switch event {
    case .waiting: return tr("Un trabajo espera al operario.")
    case .failed: return tr("Un trabajo ha fallado.")
    case .finished: return tr("Un trabajo ha terminado.")
    case .nodeCertificate: return tr("El certificado de un nodo ha cambiado: revisa EH3D-STUDIO.")
    }
}
