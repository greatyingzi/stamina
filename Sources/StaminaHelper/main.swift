import AppKit
import Foundation

if let index = CommandLine.arguments.firstIndex(of: "--smc-write-ch0i"), index + 1 < CommandLine.arguments.count, let value = UInt8(CommandLine.arguments[index + 1]) {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        print("CH0I before:", smc.readByte("CH0I", explicitSize: 1).map { String(format: "%02x", $0) } ?? "nil")
        let ok = smc.writeByte("CH0I", value: value, explicitSize: 1)
        print("write CH0I=\(value):", ok)
        print("CH0I after:", smc.readByte("CH0I", explicitSize: 1).map { String(format: "%02x", $0) } ?? "nil")
    }
    exit(0)
}

if let index = CommandLine.arguments.firstIndex(of: "--smc-write-chte"), index + 1 < CommandLine.arguments.count, let value = UInt8(CommandLine.arguments[index + 1]) {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        let target = [value, 0, 0, 0]
        print("writing CHTE:", target.map { String(format: "%02x", $0) }.joined(separator: " "))
        let ok = smc.write("CHTE", bytes: target, explicitSize: 4)
        print("write ok:", ok)
        for _ in 0..<5 {
            if let bytes = smc.read("CHTE", explicitSize: 4)?.bytes {
                print("read CHTE:", bytes.map { String(format: "%02x", $0) }.joined(separator: " "))
            }
            usleep(100_000)
        }
    }
    exit(0)
}

if CommandLine.arguments.contains("--smc-probe") {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        for key in ["CH0B", "CH0C", "CHTE", "CHIE", "bfF0", "bfD0", "bfE0", "FNum", "F0Md", "F0Tg", "F0Ac", "F0Mn", "F0Mx"] {
            if let info = smc.keyInfo(key) {
                print("key \(key): size=\(info.size) type=[\(info.type)] keyInfoResult=\(smc.debugKeyInfo(key)?.result ?? 255)")
            } else {
                print("key \(key): keyInfo failed")
            }
            if key.hasPrefix("CH0") || key == "CHTE" {
                for size in [1, 4] {
                    if let value = smc.debugReadResult(key, explicitSize: size) {
                        let hex = value.bytes.map { String(format: "%02x", $0) }.joined(separator: " ")
                        print("  size \(size): result=\(value.result) status=\(value.status) bytes=\(hex)")
                    }
                }
            } else if let value = smc.read(key, explicitSize: nil) {
                print("  bytes: \(value.bytes.map { String(format: "%02x", $0) }.joined(separator: " "))")
            }
        }
        let charge = ChargePolicy(smc: smc)
        print("charge readInhibited:", charge.readInhibited())
        let fans = FanPolicy(smc: smc)
        let (fanRecords, fanError) = fans.readFans()
        print("fans error:", fanError ?? "nil", "count:", fanRecords?.count ?? -1)
        print("fans json:", fans.readFansJSON())
    }
    exit(0)
}

if CommandLine.arguments.contains("--smc-keys") {
    let smc = SMCClient()
    guard let smc else { print("AppleSMC unavailable"); exit(1) }
    guard let count = smc.keyCount() else { print("#KEY count failed"); exit(1) }
    print("SMC key count:", count)
    var found = 0
    for index in 0..<count {
        guard let item = smc.keyAtIndex(index), item.result == 0 else { continue }
        let key = item.key
        let interesting = key.hasPrefix("CH") || key.hasPrefix("B") || key.contains("BAT") || key.contains("CHG")
        if interesting {
            found += 1
            if let info = smc.keyInfo(key) {
                print("index \(index): key=\(key) size=\(info.size) type=[\(info.type)] infoResult=\(smc.debugKeyInfo(key)?.result ?? 255)")
            } else {
                print("index \(index): key=\(key) (keyInfo failed)")
            }
        }
    }
    print("matched keys:", found)
    exit(0)
}

if CommandLine.arguments.contains("--smc-write-bf-test") {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        func show(_ label: String) {
            let a = smc.debugReadResult("bfF0", explicitSize: 1)
            let u = smc.debugReadResult("bfD0", explicitSize: 4)
            let l = smc.debugReadResult("bfE0", explicitSize: 4)
            print("\(label): bfF0 r=\(a?.result ?? 255) bytes=\(a?.bytes.map { String(format: "%02x", $0) }.joined(separator: " ") ?? "-") bfD0 r=\(u?.result ?? 255) bytes=\(u?.bytes.map { String(format: "%02x", $0) }.joined(separator: " ") ?? "-") bfE0 r=\(l?.result ?? 255) bytes=\(l?.bytes.map { String(format: "%02x", $0) }.joined(separator: " ") ?? "-")")
        }
        show("initial")
        let w0 = smc.debugWriteResult("bfF0", bytes: [0x00], explicitSize: 1)
        print("write bfF0=00: result=\(w0?.result ?? 255) status=\(w0?.status ?? 255)")
        let wu = smc.debugWriteResult("bfD0", bytes: [85, 0, 0, 0], explicitSize: 4)
        print("write bfD0=85: result=\(wu?.result ?? 255) status=\(wu?.status ?? 255)")
        let wl = smc.debugWriteResult("bfE0", bytes: [80, 0, 0, 0], explicitSize: 4)
        print("write bfE0=80: result=\(wl?.result ?? 255) status=\(wl?.status ?? 255)")
        let w2 = smc.debugWriteResult("bfF0", bytes: [0x02], explicitSize: 1)
        print("write bfF0=02: result=\(w2?.result ?? 255) status=\(w2?.status ?? 255)")
        usleep(500_000)
        show("after writes")
        let off = smc.debugWriteResult("bfF0", bytes: [0x00], explicitSize: 1)
        print("restore bfF0=00: result=\(off?.result ?? 255) status=\(off?.status ?? 255)")
        usleep(300_000)
        show("after restore")
    }
    exit(0)
}

if CommandLine.arguments.contains("--smc-write-test") {
    let smc = SMCClient()
    print("AppleSMC open:", smc != nil)
    if let smc {
        func dump(_ label: String) {
            for size in [1, 4] {
                if let v = smc.debugReadResult("CH0B", explicitSize: size) {
                    print("\(label) read size \(size): result=\(v.result) status=\(v.status) bytes=\(v.bytes.map { String(format: "%02x", $0) }.joined(separator: " "))")
                }
            }
        }
        dump("initial")
        let w1 = smc.debugWriteResult("CH0B", bytes: [0x02], explicitSize: 1)
        print("write 02 size1: result=\(w1?.result ?? 255) status=\(w1?.status ?? 255)")
        sleep(1)
        dump("after write02 size1")
        let w2 = smc.debugWriteResult("CH0B", bytes: [0x01], explicitSize: 1)
        print("write 01 size1: result=\(w2?.result ?? 255) status=\(w2?.status ?? 255)")
        sleep(1)
        dump("after write01 size1")
        let w3 = smc.debugWriteResult("CH0B", bytes: [0x00], explicitSize: 1)
        print("write 00 size1: result=\(w3?.result ?? 255) status=\(w3?.status ?? 255)")
        sleep(1)
        dump("after write00 size1")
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

    func configureChargeBand(stopPercent: Int, resumePercent: Int, withReply reply: @escaping (Bool) -> Void) {
        service.configureChargeBand(leaseID, stopPercent: stopPercent, resumePercent: resumePercent, reply: reply)
    }

    func setChargingAllowed(_ allowed: Bool, withReply reply: @escaping (Bool, String) -> Void) {
        service.setChargingAllowed(leaseID, allowed: allowed, reply: reply)
    }

    func setChargeDischarging(_ discharging: Bool, withReply reply: @escaping (Bool, String) -> Void) {
        service.setChargeDischarging(leaseID, discharging: discharging, reply: reply)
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
        // A restarted helper owns no live lease: never leave the adapter disabled.
        _ = chargePolicy.setDischarging(false)
        if fanPolicy.hasPendingRestore {
            _ = fanPolicy.restorePendingIfNeeded()
            NSLog("StaminaHelper: restored pending fan manual state")
        }
        if smc == nil { NSLog("StaminaHelper: AppleSMC unavailable") }
        NSLog("StaminaHelper: charge control mode = %@", chargePolicy.controlLabel)
    }

    private func withQueue(_ block: @escaping () -> Void) {
        queue.async(execute: block)
    }

    // MARK: - Lid lease

    func addLidLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        withQueue {
            self.lidLeases.insert(id)
            // Always re-assert pmset disablesleep: another process (e.g. a remote-desktop
            // helper) can clear SleepDisabled while our lease is still held.
            let ok = self.lidPolicy.enable()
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
                _ = self.chargePolicy.setDischarging(false)
                let result = self.chargePolicy.setAllowed(true)
                reply(result.0)
            } else {
                reply(true)
            }
        }
    }

    func configureChargeBand(_ id: UUID, stopPercent: Int, resumePercent: Int, reply: @escaping (Bool) -> Void) {
        withQueue {
            guard self.chargeLeases.contains(id) else {
                reply(false)
                return
            }
            let ok = self.chargePolicy.configure(stopPercent: stopPercent, resumePercent: resumePercent)
            NSLog("StaminaHelper: configureChargeBand(stop=%d, resume=%d) -> %@", stopPercent, resumePercent, ok ? "ok" : "rejected")
            reply(ok)
        }
    }

    func setChargeDischarging(_ id: UUID, discharging: Bool, reply: @escaping (Bool, String) -> Void) {
        withQueue {
            guard self.chargeLeases.contains(id) else {
                reply(false, "No charge lease")
                return
            }
            let result = self.chargePolicy.setDischarging(discharging)
            NSLog("StaminaHelper: setChargeDischarging(%@) -> %@ %@", discharging ? "on" : "off", result.0 ? "ok" : "failed", result.1)
            reply(result.0, result.1)
        }
    }

    func setChargingAllowed(_ id: UUID, allowed: Bool, reply: @escaping (Bool, String) -> Void) {
        withQueue {
            guard self.chargeLeases.contains(id) else {
                reply(false, "No charge lease")
                return
            }
            let result = self.chargePolicy.setAllowed(allowed)
            NSLog("StaminaHelper: setChargingAllowed(%@) [%@] -> %@ %@", allowed ? "allow" : "inhibit", self.chargePolicy.controlLabel, result.0 ? "ok" : "failed", result.1)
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
                _ = self.chargePolicy.setDischarging(false)
                _ = self.chargePolicy.setAllowed(true)
                NSLog("StaminaHelper: charge invalidated -> discharging off, charging allowed")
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
