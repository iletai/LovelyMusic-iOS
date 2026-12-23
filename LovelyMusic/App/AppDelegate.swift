import UIKit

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
}
