import Observation
import UIKit
import UserNotifications

/// Toestemming, toestelcode en het openen van een melding.
@MainActor
@Observable
final class Meldingen {
    enum Stand { case onbekend, nietGevraagd, uit, aan }

    private(set) var stand: Stand = .onbekend
    private(set) var toestelcode: String?
    private(set) var fout: String?
    /// De woning uit de melding waarop je hebt getikt.
    var geopend: String?

    func werkBij() async {
        let centrum = UNUserNotificationCenter.current()
        switch await centrum.notificationSettings().authorizationStatus {
        case .notDetermined: stand = .nietGevraagd
        case .denied: stand = .uit
        default:
            stand = .aan
            UIApplication.shared.registerForRemoteNotifications()
        }
        try? await centrum.setBadgeCount(0)
    }

    func vraagToestemming() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        await werkBij()
    }

    func geregistreerd(_ code: Data) {
        toestelcode = code.map { String(format: "%02x", $0) }.joined()
        fout = nil
    }

    func mislukt(_ e: Error) { fout = e.localizedDescription }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    @MainActor let meldingen = Meldingen()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions opties: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken code: Data) {
        meldingen.geregistreerd(code)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError fout: Error) {
        meldingen.mislukt(fout)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.content.userInfo["woning"] as? String
        await MainActor.run { meldingen.geopend = id }
    }
}
