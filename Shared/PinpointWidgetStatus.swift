import Foundation

struct PinpointWidgetStatus: Codable, Equatable {
    static let kind = "PinpointLauncher"
    private static let key = "pinpointWidgetStatus"
    private static let group = "group.app.pinpoint.ios"

    let active: Bool
    let mode: String
    let status: String
    let progress: Double
    let confirmedAt: Date?

    var staleAfter: Date? { confirmedAt?.addingTimeInterval(20) }

    private static let defaults: UserDefaults? = {
        let manager = FileManager.default
        if manager.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
            return UserDefaults(suiteName: group)
        }

        // Some re-signers add the signing team's suffix to both targets' group.
        guard let profileURL = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profile = try? Data(contentsOf: profileURL),
              let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let plist = (try? PropertyListSerialization.propertyList(from: profile[start.lowerBound..<end.upperBound], format: nil)) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String],
              let signedGroup = groups.first(where: {
                  $0.hasPrefix(group + ".") && manager.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil
              }) else { return nil }
        return UserDefaults(suiteName: signedGroup)
    }()

    static func read() -> Self? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    static func write(_ value: Self) -> Bool {
        guard let defaults, let data = try? JSONEncoder().encode(value) else { return false }
        defaults.set(data, forKey: key)
        return true
    }
}
