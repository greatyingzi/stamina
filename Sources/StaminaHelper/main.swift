import AppKit
import Foundation

if CommandLine.arguments.contains("--smc-probe") {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        for key in ["CH0B", "CH0C", "FNum", "F0Md", "F0Tg", "F0Ac", "F0Mn", "F0Mx"] {
            if let info = smc.keyInfo(key) {
                print("key \(key): size=\(info.size) type=[\(info.type)]")
            } else {
                print("key \(key): keyInfo failed")
            }
            if let value = smc.read(key, explicitSize: key.hasPrefix("CH0") ? 1 : nil) {
                print("  bytes: \(value.bytes.map { String(format: "%02x", $0) }.joined(separator: " "))")
            }
        }
        let charge = ChargePolicy(smc: smc)
        print("charge readInhibited:", charge.readInhibited())
        let fans = FanPolicy(smc: smc)
        print("fans json:", fans.readFansJSON())
    }
    exit(0)
}

final class HelperConnection: NSObject, StaminaHelperProtocol {
    private let service: HelperService
    private let leaseID = UUID()

    init(service: HelperService) {
        self.service = service
    }

    func version(withReply reply: @escaping (Int) -> Void) {
        reply(StaminaHelperConstants.helperVersion)
    }

    func ping(withReply reply: @escaping (Bool) -> Void) {
        reply(true)
    }

    func acquireLease(withReply reply: @escaping (Bool) -> Void) {
        service.addLidLease(leaseID, reply: reply)
    }

    func releaseLease(withReply reply: @escaping (Bool) -> Void) {
        service.removeLidLease(leaseID, reply: reply)
    }

    func acquireChargeLease(withReply reply: @escaping (Bool) -> Void) {
        service.addChargeLease(leaseID, reply: reply)
    }

    func releaseChargeLease(withReply reply: @escaping (Bool) -> Void) {
        service.removeChargeLease(leaseID, reply: reply)
    }

    func setChargingAllowed(_ allowed: Bool, withReply reply: @escaping (Bool, String) -> Void) {
        service.setChargingAllowed(leaseID, allowed: allowed, reply: reply)
    }

    func readChargingInhibited(withReply reply: @escaping (Bool, String) -> Void) {
        service.readChargingInhibited(reply: reply)
    }

    func readFans(withReply reply: @escaping (String) -> Void) {
        service.readFans(reply: reply)
    }

    func setFanMode(_ manual: Bool, targetRPM: Int, withReply reply: @escaping (Bool, String) -> Void) {
        service.setFanMode(leaseID, manual: manual, targetRPM: targetRPM, reply: reply)
    }

    func invalidated() {
        service.invalidate(leaseID)
    }
}

final class HelperService {
    private let queue = DispatchQueue(label: "com.greatyingzi.stamina.helper.policy")
    private let smc: SMCClient?
    private let lidPolicy = LidSleepPolicy()
    private let chargePolicy: ChargePolicy
    private let fanPolicy: FanPolicy
    private var lidLeases: Set<UUID> = []
    private var chargeLeases: Set<UUID> = []
    private var fanOwners: Set<UUID> = []

    init() {
        let smc = SMCClient()
        self.smc = smc
        self.chargePolicy = ChargePolicy(smc: smc)
        self.fanPolicy = FanPolicy(smc: smc)

        // Fail-safe restore after a helper crash/reboot: before serving any new
        // connection, put every controlled state back to the harmless default.
        if lidPolicy.hasPendingRestore {
            _ = lidPolicy.restorePendingIfNeeded()
            NSLog("StaminaHelper: restored pending lid lease")
        }
        if chargePolicy.hasPendingRestore {
            _ = chargePolicy.restorePendingIfNeeded()
            NSLog("StaminaHelper: restored pending charge limit")
        }
        if fanPolicy.hasPendingRestore {
            _ = fanPolicy.restorePendingIfNeeded()
            NSLog("StaminaHelper: restored pending fan manual state")
        }
        if smc == nil { NSLog("StaminaHelper: AppleSMC unavailable") }
    }

    private func withQueue(_ block: @escaping () -> Void) {
        queue.async(execute: block)
    }

    // MARK: - Lid lease

    func addLidLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        withQueue {
            let wasEmpty = self.lidLeases.isEmpty
            self.lidLeases.insert(id)
            let ok = wasEmpty ? self.lidPolicy.enable() : true
            if !ok { self.lidLeases.remove(id) }
            NSLog("StaminaHelper: lid acquire %@ -> %@ (leases=%d)", id.uuidString, ok ? "ok" : "failed", self.lidLeases.count)
            reply(ok)
        }
    }

    func removeLidLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        withQueue {
            let removed = self.lidLeases.remove(id) != nil
            var ok = true
            if removed && self.lidLeases.isEmpty {
                ok = self.lidPolicy.disable()
                NSLog("StaminaHelper: lid released last lease -> %@", ok ? "ok" : "failed")
            }
            reply(ok)
        }
    }

    // MARK: - Charge lease + control

    func addChargeLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        withQueue {
            self.chargeLeases.insert(id)
            reply(true)
        }
    }

    func removeChargeLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        withQueue {
            let removed = self.chargeLeases.remove(id) != nil
            if removed && self.chargeLeases.isEmpty {
                let result = self.chargePolicy.setAllowed(true)
                reply(result.0)
            } else {
                reply(true)
            }
        }
    }

    func setChargingAllowed(_ id: UUID, allowed: Bool, reply: @escaping (Bool, String) -> Void) {
        withQueue {
            guard self.chargeLeases.contains(id) else {
                reply(false, "No charge lease")
                return
            }
            let result = self.chargePolicy.setAllowed(allowed)
            NSLog("StaminaHelper: setChargingAllowed(%@) -> %@ %@", allowed ? "allow" : "inhibit", result.0 ? "ok" : "failed", result.1)
            reply(result.0, result.1)
        }
    }

    func readChargingInhibited(reply: @escaping (Bool, String) -> Void) {
        withQueue {
            let result = self.chargePolicy.readInhibited()
            reply(result.inhibited, result.error)
        }
    }

    // MARK: - Fans

    func readFans(reply: @escaping (String) -> Void) {
        withQueue {
            reply(self.fanPolicy.readFansJSON())
        }
    }

    func setFanMode(_ id: UUID, manual: Bool, targetRPM: Int, reply: @escaping (Bool, String) -> Void) {
        withQueue {
            let result = self.fanPolicy.setMode(manual: manual, targetRPM: targetRPM)
            if manual {
                if result.0 { self.fanOwners.insert(id) } else { self.fanOwners.remove(id) }
            } else {
                self.fanOwners.remove(id)
            }
            NSLog("StaminaHelper: setFanMode(%@, %d) -> %@ %@", manual ? "manual" : "auto", targetRPM, result.0 ? "ok" : "failed", result.1)
            reply(result.0, result.1)
        }
    }

    // MARK: - Connection invalidated

    func invalidate(_ id: UUID) {
        withQueue {
            if self.lidLeases.remove(id) != nil && self.lidLeases.isEmpty {
                _ = self.lidPolicy.disable()
                NSLog("StaminaHelper: lid invalidated -> released last lease")
            }
            if self.chargeLeases.remove(id) != nil && self.chargeLeases.isEmpty {
                _ = self.chargePolicy.setAllowed(true)
                NSLog("StaminaHelper: charge invalidated -> charging allowed")
            }
            if self.fanOwners.remove(id) != nil && self.fanOwners.isEmpty {
                _ = self.fanPolicy.setMode(manual: false, targetRPM: 0)
                NSLog("StaminaHelper: fan invalidated -> auto")
            }
        }
    }
}

final class HelperListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let service: HelperService

    init(service: HelperService) {
        self.service = service
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        let bundleID = NSRunningApplication(processIdentifier: newConnection.processIdentifier)?.bundleIdentifier ?? ""
        guard bundleID == StaminaConstants.bundleIdentifier else {
            NSLog("StaminaHelper: rejected connection from bundle %@", bundleID)
            return false
        }

        let connection = HelperConnection(service: service)
        newConnection.exportedInterface = NSXPCInterface(with: StaminaHelperProtocol.self)
        newConnection.exportedObject = connection
        newConnection.invalidationHandler = { connection.invalidated() }
        newConnection.resume()
        return true
    }
}

let service = HelperService()
let listener = NSXPCListener(machServiceName: StaminaHelperConstants.machService)
let delegate = HelperListenerDelegate(service: service)
listener.delegate = delegate
listener.resume()
RunLoop.main.run()
