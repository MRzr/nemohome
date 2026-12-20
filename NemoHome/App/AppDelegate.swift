import UIKit
import CloudKit
import UserNotifications

/// Receives household invitations. iOS hands an accepted iCloud share to the scene delegate,
/// both when the app is running and when the invitation launches it.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Silent pushes let iCloud deliver changes from the other iPhone right away.
        application.registerForRemoteNotifications()
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Show NEMO's notifications as banners even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    /// A tap on "Jsi u Albertu" opens that card.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let raw = response.notification.request.content.userInfo["cardID"] as? String,
              let id = UUID(uuidString: raw) else { return }
        await MainActor.run {
            AppStore.live?.openCardID = id
        }
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Task { @MainActor in AppStore.live?.acceptInvite(cloudKitShareMetadata) }
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // The invitation launched the app: wait for the store, then accept.
        guard let metadata = connectionOptions.cloudKitShareMetadata else { return }
        Task { @MainActor in
            for _ in 0..<50 where AppStore.live == nil { try? await Task.sleep(for: .milliseconds(100)) }
            AppStore.live?.acceptInvite(metadata)
        }
    }
}
