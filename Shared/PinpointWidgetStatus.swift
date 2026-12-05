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

    private static var defaults: UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else { return nil }
        return UserDefaults(suiteName: group)
    }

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
