import Foundation

enum StaminaHelperConstants {
    static let label = "com.greatyingzi.stamina.helper"
    static let machService = "com.greatyingzi.stamina.helper"
    static let plistName = "com.greatyingzi.stamina.helper.plist"
    static let daemonPlistPath = "/Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist"
    static let pendingPath = "/Library/Application Support/Stamina/lid-awake.pending"
    static let chargePendingPath = "/Library/Application Support/Stamina/charge-limit.pending"
    static let fanPendingPath = "/Library/Application Support/Stamina/fan-manual.pending"
    static let helperVersion = 4
}

/// XPC protocol implemented by the root helper (lid + charge + fans; wire version 3).
@objc protocol StaminaHelperProtocol {
    func version(withReply reply: @escaping (Int) -> Void)
    func ping(withReply reply: @escaping (Bool) -> Void)
    func acquireLease(withReply reply: @escaping (Bool) -> Void)
    func releaseLease(withReply reply: @escaping (Bool) -> Void)
    func acquireChargeLease(withReply reply: @escaping (Bool) -> Void)
    func releaseChargeLease(withReply reply: @escaping (Bool) -> Void)
    func configureChargeBand(stopPercent: Int, resumePercent: Int, withReply reply: @escaping (Bool) -> Void)
    func setChargingAllowed(_ allowed: Bool, withReply reply: @escaping (Bool, String) -> Void)
    func setChargeDischarging(_ discharging: Bool, withReply reply: @escaping (Bool, String) -> Void)
    func readChargingInhibited(withReply reply: @escaping (Bool, String) -> Void)
    func readFans(withReply reply: @escaping (String) -> Void)
    func setFanMode(_ manual: Bool, targetRPM: Int, withReply reply: @escaping (Bool, String) -> Void)
}

/// Test seam for the Awake module's lid-awake helper.
protocol LidAwakeControlling {
    func acquire(completion: @escaping (Bool) -> Void)
    func release(completion: @escaping (Bool) -> Void)
    func ping(completion: @escaping (Bool) -> Void)
}

/// One XPC connection shared by all modules (Awake, Charging, Fans).
/// Handles lid lease, charge lease/SMC actions, and fan SMC read/write.
class HelperClient: LidAwakeControlling {
    private var connection: NSXPCConnection?
    private var invalidationHandlers: [() -> Void] = []

    func addInvalidationHandler(_ handler: @escaping () -> Void) {
        invalidationHandlers.append(handler)
    }

    private func ensureConnection() -> NSXPCConnection? {
        if let connection = connection {
            return connection
        }
        let newConnection = NSXPCConnection(machServiceName: StaminaHelperConstants.machService, options: [])
        newConnection.remoteObjectInterface = NSXPCInterface(with: StaminaHelperProtocol.self)
        newConnection.invalidationHandler = { [weak self] in
            DispatchQueue.main.async {
                self?.connection = nil
                for handler in self?.invalidationHandlers ?? [] { handler() }
            }
        }
        newConnection.resume()
        connection = newConnection
        return newConnection
    }

    private func proxy(errorHandler: @escaping () -> Void) -> StaminaHelperProtocol? {
        guard let connection = ensureConnection() else { return nil }
        let proxy = connection.remoteObjectProxyWithErrorHandler { [weak self] _ in
            DispatchQueue.main.async {
                self?.connection?.invalidate()
                self?.connection = nil
                errorHandler()
            }
        }
        return proxy as? StaminaHelperProtocol
    }

    private func invokeBool(_ call: (StaminaHelperProtocol, @escaping (Bool) -> Void) -> Void, completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy(errorHandler: { completion(false) }) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        call(proxy) { ok in DispatchQueue.main.async { completion(ok) } }
    }

    // MARK: - Lid lease

    func acquire(completion: @escaping (Bool) -> Void) {
        invokeBool({ proxy, reply in proxy.acquireLease(withReply: reply) }, completion: completion)
    }

    func release(completion: @escaping (Bool) -> Void) {
        invokeBool({ proxy, reply in proxy.releaseLease(withReply: reply) }, completion: completion)
    }

    func ping(completion: @escaping (Bool) -> Void) {
        invokeBool({ proxy, reply in proxy.ping(withReply: reply) }, completion: completion)
    }

    // MARK: - Helper version / update detection

    func version(completion: @escaping (Int?) -> Void) {
        guard let proxy = proxy(errorHandler: { completion(nil) }) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        proxy.version { value in
            DispatchQueue.main.async { completion(value) }
        }
    }

    // MARK: - Charge lease / control

    func acquireChargeLease(completion: @escaping (Bool) -> Void) {
        invokeBool({ proxy, reply in proxy.acquireChargeLease(withReply: reply) }, completion: completion)
    }

    func releaseChargeLease(completion: @escaping (Bool) -> Void) {
        invokeBool({ proxy, reply in proxy.releaseChargeLease(withReply: reply) }, completion: completion)
    }

    func configureChargeBand(stopPercent: Int, resumePercent: Int, completion: @escaping (Bool) -> Void) {
        // An older helper may not implement this new method. Do not invalidate the
        // shared connection on that error, or the lid lease would churn until update.
        guard let connection = ensureConnection() else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        let handler: (Error) -> Void = { _ in DispatchQueue.main.async { completion(false) } }
        guard let proxy = connection.remoteObjectProxyWithErrorHandler(handler) as? StaminaHelperProtocol else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        proxy.configureChargeBand(stopPercent: stopPercent, resumePercent: resumePercent) { ok in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    func setChargeDischarging(_ discharging: Bool, completion: @escaping (Bool, String) -> Void) {
        guard let proxy = proxy(errorHandler: { DispatchQueue.main.async { completion(false, "Helper connection failed") } }) else {
            DispatchQueue.main.async { completion(false, "Helper not running") }
            return
        }
        proxy.setChargeDischarging(discharging) { ok, message in
            DispatchQueue.main.async { completion(ok, message) }
        }
    }

    func setChargingAllowed(_ allowed: Bool, completion: @escaping (Bool, String) -> Void) {
        guard let proxy = proxy(errorHandler: { DispatchQueue.main.async { completion(false, "Helper connection failed") } }) else {
            DispatchQueue.main.async { completion(false, "Helper not running") }
            return
        }
        proxy.setChargingAllowed(allowed) { ok, message in
            DispatchQueue.main.async { completion(ok, message) }
        }
    }

    func readChargingInhibited(completion: @escaping (Bool, String) -> Void) {
        guard let proxy = proxy(errorHandler: { DispatchQueue.main.async { completion(false, "Helper connection failed") } }) else {
            DispatchQueue.main.async { completion(false, "Helper not running") }
            return
        }
        proxy.readChargingInhibited { inhibited, message in
            DispatchQueue.main.async { completion(inhibited, message) }
        }
    }

    // MARK: - Fans

    func readFans(completion: @escaping (String?) -> Void) {
        guard let proxy = proxy(errorHandler: { DispatchQueue.main.async { completion(nil) } }) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        proxy.readFans { json in
            DispatchQueue.main.async { completion(json.isEmpty ? nil : json) }
        }
    }

    func setFanMode(manual: Bool, targetRPM: Int, completion: @escaping (Bool, String) -> Void) {
        guard let proxy = proxy(errorHandler: { DispatchQueue.main.async { completion(false, "Helper connection failed") } }) else {
            DispatchQueue.main.async { completion(false, "Helper not running") }
            return
        }
        proxy.setFanMode(manual, targetRPM: targetRPM) { ok, message in
            DispatchQueue.main.async { completion(ok, message) }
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
        FileManager.default.fileExists(atPath: StaminaHelperConstants.daemonPlistPath)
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
                    if trimmedOutput.contains("STAMINA_HELPER_INSTALLED") {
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
