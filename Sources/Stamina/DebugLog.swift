import Foundation

/// Tiny append-only debug log used while validating the helper v2 rollout.
enum DebugLog {
    static let url = URL(fileURLWithPath: "/tmp/stamina-debug.log")

    static func write(_ message: String) {
        let line = "\(Date().timeIntervalSince1970) \(message)\n"
        let data = Data(line.utf8)
        if FileManager.default.fileExists(atPath: url.path) {
            if let handle = try? FileHandle(forWritingTo: url) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            }
        } else {
            try? data.write(to: url)
        }
    }
}
