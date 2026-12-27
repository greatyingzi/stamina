import Foundation

/// Starts Stamina at login with a per-user LaunchAgent.
/// SMAppService.mainApp is unreliable for ad-hoc-signed, non-notarized builds
/// (it reports .notFound here), while ~/Library/LaunchAgents needs no approval.
enum LoginItemManager {
    static let label = "com.greatyingzi.stamina.login"

    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    /// Returns an error message, or nil on success.
    static func enable() -> String? {
        let appPath = Bundle.main.bundlePath
        let executable = appPath + "/Contents/MacOS/Stamina"
        guard FileManager.default.isExecutableFile(atPath: executable) else {
            return "Stamina's executable is missing. Move Stamina.app to /Applications and try again."
        }

        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
        	<key>Label</key>
        	<string>\(label)</string>
        	<key>ProgramArguments</key>
        	<array>
        		<string>\(escapeXML(executable))</string>
        	</array>
        	<key>RunAtLoad</key>
        	<true/>
        	<key>ProcessType</key>
        	<string>Interactive</string>
        	<key>LimitLoadToSessionType</key>
        	<string>Aqua</string>
        </dict>
        </plist>
        """

        do {
            try FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try xml.write(to: plistURL, atomically: true, encoding: .utf8)
        } catch {
            return error.localizedDescription
        }

        let uid = getuid()
        _ = runLaunchctl(["bootout", "gui/\(uid)/\(label)"])
        let bootstrap = runLaunchctl(["bootstrap", "gui/\(uid)", plistURL.path])
        if bootstrap != 0 {
            let status = runLaunchctl(["print", "gui/\(uid)/\(label)"])
            if status != 0 {
                try? FileManager.default.removeItem(at: plistURL)
                return "Could not register the login item (launchctl exit \(bootstrap))."
            }
        }
        return nil
    }

    /// Returns an error message, or nil on success.
    static func disable() -> String? {
        let uid = getuid()
        _ = runLaunchctl(["bootout", "gui/\(uid)/\(label)"])
        if FileManager.default.fileExists(atPath: plistURL.path) {
            do {
                try FileManager.default.removeItem(at: plistURL)
            } catch {
                return error.localizedDescription
            }
        }
        return nil
    }

    private static func runLaunchctl(_ arguments: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            return -1
        }
    }

    private static func escapeXML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
