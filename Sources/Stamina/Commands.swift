import Foundation

enum StaminaConstants {
    static let bundleIdentifier = "com.greatyingzi.stamina"
    static let commandNotification = Notification.Name("com.greatyingzi.stamina.command")
}

enum StaminaVersion {
    static let fallback = "0.2.13"

    static var current: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? fallback
    }
}
