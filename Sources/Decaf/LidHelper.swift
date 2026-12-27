import Foundation

enum DecafHelperConstants {
    static let label = "com.greatyingzi.decaf.helper"
    static let machService = "com.greatyingzi.decaf.helper"
    static let plistName = "com.greatyingzi.decaf.helper.plist"
    static let daemonPlistPath = "/Library/LaunchDaemons/com.greatyingzi.decaf.helper.plist"
    static let pendingPath = "/Library/Application Support/Decaf/lid-awake.pending"
}

/// XPC protocol implemented by the root helper.
@objc protocol DecafLidHelperProtocol {
    func acquireLease(withReply reply: @escaping (Bool) -> Void)
    func releaseLease(withReply reply: @escaping (Bool) -> Void)
    func ping(withReply reply: @escaping (Bool) -> Void)
}

/// Test seam for the lid-awake helper.
protocol LidAwakeControlling {
    func acquire(completion: @escaping (Bool) -> Void)
    func release(completion: @escaping (Bool) -> Void)
    func ping(completion: @escaping (Bool) -> Void)
}

/// Talks to the root helper over XPC. The helper owns the machine-wide
/// disablesleep setting and restores it on connection loss or helper restart.
final class LidHelperClient: LidAwakeControlling {
    private var connection: NSXPCConnection?
    /// Called on the main queue when the XPC connection is invalidated (helper crash/restart/absent).
    var onConnectionInvalidated: (() -> Void)?

    private func ensureConnection() -> NSXPCConnection? {
        if let connection = connection {
            return connection
        }
        let newConnection = NSXPCConnection(machServiceName: DecafHelperConstants.machService, options: [])
        newConnection.remoteObjectInterface = NSXPCInterface(with: DecafLidHelperProtocol.self)
        newConnection.invalidationHandler = { [weak self] in
            DispatchQueue.main.async {
                self?.connection = nil
                self?.onConnectionInvalidated?()
            }
        }
        newConnection.resume()
        connection = newConnection
        return newConnection
    }

    private func proxy(errorHandler: @escaping () -> Void) -> DecafLidHelperProtocol? {
        guard let connection = ensureConnection() else { return nil }
        let proxy = connection.remoteObjectProxyWithErrorHandler { [weak self] _ in
            DispatchQueue.main.async {
                self?.connection?.invalidate()
                self?.connection = nil
                errorHandler()
            }
        }
        return proxy as? DecafLidHelperProtocol
    }

    func acquire(completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy(errorHandler: { completion(false) }) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        proxy.acquireLease { ok in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    func release(completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy(errorHandler: { completion(false) }) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        proxy.releaseLease { ok in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    func ping(completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy(errorHandler: { completion(false) }) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        proxy.ping { ok in
            DispatchQueue.main.async { completion(ok) }
        }
    }
}

/// Installs the legacy LaunchDaemon using a one-time administrator prompt
/// (osascript "with administrator privileges"). No notarization is required
/// for a LaunchDaemon that lives in /Library/LaunchDaemons.
struct LidHelperInstallError: Error {
    let message: String
}

enum LidHelperInstaller {
    static var scriptURL: URL? {
        Bundle.main.url(forResource: "install-helper", withExtension: "sh")
    }

    static var isPlistInstalled: Bool {
        FileManager.default.fileExists(atPath: DecafHelperConstants.daemonPlistPath)
    }

    static func install(completion: @escaping (Result<Void, LidHelperInstallError>) -> Void) {
        guard let scriptURL = scriptURL else {
            DispatchQueue.main.async {
                completion(.failure(LidHelperInstallError(message: "install-helper.sh is missing from the app bundle.")))
            }
            return
        }

        let escapedPath = scriptURL.path
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escapedPath)\" with administrator privileges"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        process.terminationHandler = { finished in
            let output = String(data: outputPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let errorOutput = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            DispatchQueue.main.async {
                if finished.terminationStatus == 0 {
                    let trimmedOutput = output.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmedOutput.contains("DECAF_HELPER_INSTALLED") {
                        completion(.success(()))
                    } else {
                        completion(.failure(LidHelperInstallError(message: trimmedOutput.isEmpty ? "The helper installer returned no confirmation." : trimmedOutput)))
                    }
                } else {
                    let message = errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
                    completion(.failure(LidHelperInstallError(message: message.isEmpty ? "Helper installation failed (exit \(finished.terminationStatus))." : message)))
                }
            }
        }

        do {
            try process.run()
        } catch {
            DispatchQueue.main.async {
                completion(.failure(LidHelperInstallError(message: error.localizedDescription)))
            }
        }
    }
}
