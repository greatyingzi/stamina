import Foundation

enum DecafConstants {
    static let bundleIdentifier = "com.greatyingzi.decaf"
    static let commandNotification = Notification.Name("com.greatyingzi.decaf.command")
}

enum DecafVersion {
    static let fallback = "0.1.1"

    static var current: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? fallback
    }
}
