import UIKit
import os

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        TelemetryManager.shared.logBreadcrumb("App finished launching")
        // Configure category at launch but defer activation to the playback path.
        AudioSessionManager.setCategory()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        MainActor.assumeIsolated {
            APNsManager.shared.handleDeviceTokenRegistration(deviceToken)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        TelemetryManager.shared.recordError(error, additionalInfo: ["context": "apns_registration"])
        os_log(.error, "Remote notification registration failed: %{public}@", error.localizedDescription)
    }
}
