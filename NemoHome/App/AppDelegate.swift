import UIKit
import CloudKit

/// Receives household invitations. iOS hands an accepted iCloud share to the scene delegate,
/// both when the app is running and when the invitation launches it.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Silent pushes let iCloud deliver changes from the other iPhone right away.
        application.registerForRemoteNotifications()
        return true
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
