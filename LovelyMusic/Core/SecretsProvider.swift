import Foundation

/// Loads configuration from `Secrets.plist` (excluded from source control).
/// See `Secrets.plist.example` for the required structure.
enum SecretsProvider {

    private static let secrets: [String: String] = {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let dict = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: String]
        else {
            return [:]
        }
        return dict
    }()

    // MARK: - Push Notifications

    /// Base URL for the Cloudflare Worker APNs dispatcher.
    static var pushNotificationBaseURL: URL? {
        guard let value = secrets["PUSH_NOTIFICATION_BASE_URL"], !value.isEmpty,
            !value.uppercased().contains("XXXXXX"), !value.uppercased().contains("YOUR_")
        else { return nil }
        return URL(string: value)
    }
}
