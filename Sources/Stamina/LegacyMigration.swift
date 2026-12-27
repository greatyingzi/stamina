import Foundation

enum LegacyMigration {
    private static let oldSuite = "com.greatyingzi.decaf"
    private static let migrationKey = "legacyMigrated.fromDecaf"

    /// Copy the few Awake preference keys from the old Decaf bundle domain on first run.
    static func migrateDefaultsIfNeeded(into defaults: UserDefaults) {
        guard defaults.object(forKey: migrationKey) == nil else { return }
        let keys = [
            "allowDisplaySleep", "showCountdownInMenuBar", "autoStartOnLaunch", "defaultDurationID",
            "stopAtLowBattery", "lowBatteryThreshold", "keepAwakeWithLidClosed", "launchAtLoginPreference",
        ]
        if let old = UserDefaults(suiteName: oldSuite) {
            for key in keys {
                if defaults.object(forKey: key) == nil, let value = old.object(forKey: key) {
                    defaults.set(value, forKey: key)
                }
            }
        }
        defaults.set(true, forKey: migrationKey)
    }

    /// Remove the old Decaf per-user LaunchAgent (if present) so it does not try to launch the old app.
    static func removeLegacyLoginAgentIfNeeded() {
        let path = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/com.greatyingzi.decaf.login.plist")
        guard FileManager.default.fileExists(atPath: path.path) else { return }
        let uid = getuid()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = ["bootout", "gui/\(uid)/com.greatyingzi.decaf.login"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
        try? FileManager.default.removeItem(at: path)
    }
}
