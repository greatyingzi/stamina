import Foundation

// MARK: - Charge limit (AppleSMC)

/// Apple Silicon charging control has several generations:
/// - bfF0/bfD0/bfE0: firmware-managed limits (newer macOS 26/27-era firmware),
///   values are ui32 percentages stored little-endian, activation 0x02.
/// - CHTE: single 4-byte Tahoe key, 01 00 00 00 disables, 00 00 00 00 enables.
/// - CH0B/CH0C: classic legacy keys, 02 inhibits, 00 allows.
/// Detection is by SMC key presence, never by macOS version.
final class ChargePolicy {
    enum Mode {
        case firmware
        case tahoe
        case legacy
        case unsupported
    }

    let pendingURL: URL
    private let smc: SMCClient?
    private(set) var mode: Mode
    private(set) var stopPercent: Int = 85
    private(set) var resumePercent: Int = 80

    init(
        smc: SMCClient?,
        pendingURL: URL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["STAMINA_HELPER_CHARGE_PENDING"] ?? StaminaHelperConstants.chargePendingPath)
    ) {
        self.smc = smc
        self.pendingURL = pendingURL
        if let smc = smc {
            if smc.hasKey("bfF0") && smc.hasKey("bfD0") && smc.hasKey("bfE0") {
                self.mode = .firmware
            } else if smc.hasKey("CHTE") {
                self.mode = .tahoe
            } else if smc.hasKey("CH0B") {
                self.mode = .legacy
            } else {
                self.mode = .unsupported
            }
        } else {
            self.mode = .unsupported
        }
    }

    var controlLabel: String {
        switch mode {
        case .firmware: return "firmware-managed bfF0/bfD0/bfE0"
        case .tahoe: return "Tahoe CHTE"
        case .legacy: return "legacy CH0B/CH0C"
        case .unsupported: return "unsupported"
        }
    }

    var isSupported: Bool { mode != .unsupported }

    func configure(stopPercent: Int, resumePercent: Int) -> Bool {
        let stop = min(95, max(50, stopPercent))
        let resume = min(stop - 5, max(40, resumePercent))
        guard resume < stop else { return false }
        let oldStop = self.stopPercent
        let oldResume = self.resumePercent
        self.stopPercent = stop
        self.resumePercent = resume
        // A firmware-managed limit keeps its own upper/lower keys; changing the band
        // while inhibited must rewrite bfD0/bfE0 (applyFirmware compares and repairs).
        if mode == .firmware, let smc = smc, smc.readByte("bfF0", explicitSize: 1) == 0x02 {
            let result = applyFirmware(smc: smc, allowed: false)
            if !result.0 {
                self.stopPercent = oldStop
                self.resumePercent = oldResume
                return false
            }
        }
        return true
    }

    var hasPendingRestore: Bool {
        FileManager.default.fileExists(atPath: pendingURL.path)
    }

    /// Returns (ok, errorMessage). allowed=false activates the limit/band; allowed=true
    /// returns to normal charging and clears the journal.
    func setAllowed(_ allowed: Bool) -> (Bool, String) {
        guard let smc = smc else { return (false, "AppleSMC unavailable") }
        guard mode != .unsupported else {
            return (false, "Unsupported charging firmware (no bfF0/CHTE/CH0B keys)")
        }

        if !allowed { _ = writePending() }
        let result = apply(smc: smc, allowed: allowed)
        if result.0 {
            if allowed { _ = removePending() }
            return result
        }

        if !allowed {
            // Roll back to the harmless state (charging allowed).
            _ = apply(smc: smc, allowed: true)
            _ = removePending()
        }
        return result
    }

    func restorePendingIfNeeded() -> Bool {
        guard hasPendingRestore else { return true }
        return setAllowed(true).0
    }

    /// CH0I is the adapter-disable / forced-discharge key discovered by the Battery.app project.
    /// It is independent of the charge-inhibit key: only use it while an inhibit is also set.
    func setDischarging(_ on: Bool) -> (Bool, String) {
        guard let smc = smc else { return (false, "AppleSMC unavailable") }
        guard let current = smc.readByte("CH0I", explicitSize: 1) else {
            return (false, "CH0I not available")
        }
        let target: UInt8 = on ? 0x01 : 0x00
        if current == target { return (true, "") }
        guard smc.writeByte("CH0I", value: target, explicitSize: 1) else {
            return (false, "CH0I write failed")
        }
        for _ in 0..<20 {
            if smc.readByte("CH0I", explicitSize: 1) == target { return (true, "") }
            usleep(50_000)
        }
        return (false, "CH0I readback mismatch")
    }

    func readInhibited() -> (inhibited: Bool, ok: Bool, error: String) {
        guard let smc = smc else { return (false, false, "AppleSMC unavailable") }
        switch mode {
        case .firmware:
            guard let activation = smc.readByte("bfF0", explicitSize: 1) else {
                return (false, false, "bfF0 read failed")
            }
            return (activation == 0x02, true, "")
        case .tahoe:
            guard let bytes = smc.read("CHTE", explicitSize: 4)?.bytes, bytes.count == 4 else {
                return (false, false, "CHTE read failed")
            }
            return (bytes.contains(where: { $0 != 0 }), true, "")
        case .legacy:
            guard let value = smc.readByte("CH0B", explicitSize: 1) else {
                return (false, false, "CH0B read failed")
            }
            return (value != 0, true, "")
        case .unsupported:
            return (false, false, "Unsupported charging firmware (no bfF0/CHTE/CH0B keys)")
        }
    }

    private func apply(smc: SMCClient, allowed: Bool) -> (Bool, String) {
        switch mode {
        case .firmware: return applyFirmware(smc: smc, allowed: allowed)
        case .tahoe: return applyTahoe(smc: smc, allowed: allowed)
        case .legacy: return applyLegacy(smc: smc, allowed: allowed)
        case .unsupported: return (false, "Unsupported charging firmware")
        }
    }

    private func readFirmwarePercent(_ key: String, smc: SMCClient) -> Int? {
        guard let bytes = smc.read(key, explicitSize: 4)?.bytes, bytes.count == 4 else { return nil }
        let value = Int(bytes[0]) | (Int(bytes[1]) << 8) | (Int(bytes[2]) << 16) | (Int(bytes[3]) << 24)
        return value
    }

    private func encodeFirmwarePercent(_ value: Int) -> [UInt8] {
        return [UInt8(value & 0xff), 0, 0, 0]
    }

    private func applyFirmware(smc: SMCClient, allowed: Bool) -> (Bool, String) {
        if allowed {
            guard let activation = smc.readByte("bfF0", explicitSize: 1) else {
                return (false, "bfF0 read failed")
            }
            if activation == 0x00 { return (true, "") }
            guard smc.writeByte("bfF0", value: 0x00, explicitSize: 1) else {
                return (false, "bfF0 deactivate write failed")
            }
            for _ in 0..<20 {
                if smc.readByte("bfF0", explicitSize: 1) == 0x00 { return (true, "") }
                usleep(50_000)
            }
            return (false, "bfF0 did not deactivate")
        }

        let upper = stopPercent
        let lower = resumePercent
        if smc.readByte("bfF0", explicitSize: 1) == 0x02,
           readFirmwarePercent("bfD0", smc: smc) == upper,
           readFirmwarePercent("bfE0", smc: smc) == lower {
            return (true, "")
        }

        // Required write order: deactivate, upper, lower, activate.
        guard smc.writeByte("bfF0", value: 0x00, explicitSize: 1) else {
            return (false, "bfF0 deactivate write failed")
        }
        guard smc.write("bfD0", bytes: encodeFirmwarePercent(upper), explicitSize: 4) else {
            return (false, "bfD0 upper write failed")
        }
        guard smc.write("bfE0", bytes: encodeFirmwarePercent(lower), explicitSize: 4) else {
            return (false, "bfE0 lower write failed")
        }
        guard smc.writeByte("bfF0", value: 0x02, explicitSize: 1) else {
            return (false, "bfF0 activate write failed")
        }

        for _ in 0..<20 {
            if smc.readByte("bfF0", explicitSize: 1) == 0x02,
               readFirmwarePercent("bfD0", smc: smc) == upper,
               readFirmwarePercent("bfE0", smc: smc) == lower {
                return (true, "")
            }
            usleep(50_000)
        }
        return (false, "firmware charge limit readback mismatch")
    }

    private func applyTahoe(smc: SMCClient, allowed: Bool) -> (Bool, String) {
        let target: [UInt8] = allowed ? [0x00, 0, 0, 0] : [0x01, 0, 0, 0]
        guard smc.write("CHTE", bytes: target, explicitSize: 4) else {
            return (false, "CHTE write failed")
        }
        for _ in 0..<20 {
            if let bytes = smc.read("CHTE", explicitSize: 4)?.bytes, bytes.count == 4 {
                let active = bytes.contains(where: { $0 != 0 })
                if allowed ? !active : active { return (true, "") }
            }
            usleep(50_000)
        }
        return (false, "CHTE readback mismatch")
    }

    private func applyLegacy(smc: SMCClient, allowed: Bool) -> (Bool, String) {
        let target: UInt8 = allowed ? 0x00 : 0x02
        guard smc.writeByte("CH0B", value: target, explicitSize: 1) else {
            return (false, "CH0B write failed")
        }
        if smc.hasKey("CH0C") {
            guard smc.writeByte("CH0C", value: target, explicitSize: 1) else {
                return (false, "CH0C write failed")
            }
        }
        for _ in 0..<20 {
            if let value = smc.readByte("CH0B", explicitSize: 1) {
                if allowed ? (value == 0) : (value != 0) { return (true, "") }
            }
            usleep(50_000)
        }
        return (false, "CH0B readback mismatch")
    }

    private func writePending() -> Bool {
        do {
            try FileManager.default.createDirectory(at: pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "charge-inhibited".write(to: pendingURL, atomically: true, encoding: .utf8)
            return true
        } catch { return false }
    }

    @discardableResult
    private func removePending() -> Bool {
        do { try FileManager.default.removeItem(at: pendingURL); return true } catch { return false }
    }
}

// MARK: - Fan control (AppleSMC fan keys, ported from macfan-rs)

struct HelperFanRecord: Codable {
    let index: Int
    let current: Double
    let min: Double
    let max: Double
    let target: Double
    let forced: Bool
}

final class FanPolicy {
    let pendingURL: URL
    private let smc: SMCClient?
    private static let fanChars = Array("0123456789ABCDEFGHIJ")

    init(
        smc: SMCClient?,
        pendingURL: URL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["STAMINA_HELPER_FAN_PENDING"] ?? StaminaHelperConstants.fanPendingPath)
    ) {
        self.smc = smc
        self.pendingURL = pendingURL
    }

    var hasPendingRestore: Bool {
        FileManager.default.fileExists(atPath: pendingURL.path)
    }

    func readFans() -> ([HelperFanRecord]?, String?) {
        guard let smc else { return (nil, "AppleSMC unavailable") }
        guard let countValue = smc.readByte("FNum", explicitSize: 1) else {
            return (nil, "FNum read failed")
        }
        let count = min(Int(countValue), FanPolicy.fanChars.count)
        var fans: [HelperFanRecord] = []
        for index in 0..<count {
            let c = FanPolicy.fanChars[index]
            guard let current = smc.readFanNumber("F\(c)Ac"),
                  let minRPM = smc.readFanNumber("F\(c)Mn"),
                  let maxRPM = smc.readFanNumber("F\(c)Mx") else {
                return (nil, "fan \(index) speed keys unreadable")
            }
            let target = smc.readFanNumber("F\(c)Tg") ?? 0
            let mode = smc.readByte("F\(c)Md", explicitSize: 1) ?? 0
            fans.append(HelperFanRecord(index: index, current: current, min: minRPM, max: maxRPM, target: target, forced: mode != 0))
        }
        return (fans, nil)
    }

    func readFansJSON() -> String {
        let (fans, error) = readFans()
        guard let fans, error == nil else { return "" }
        if let data = try? JSONEncoder().encode(fans), let json = String(data: data, encoding: .utf8) {
            return json
        }
        return ""
    }

    func restorePendingIfNeeded() -> Bool {
        guard hasPendingRestore else { return true }
        let result = setMode(manual: false, targetRPM: 0)
        return result.0
    }

    /// manual=false: all fans back to system auto. manual=true: all fans to the
    /// same target RPM, clamped per fan to that fan's own [min, max].
    func setMode(manual: Bool, targetRPM: Int) -> (Bool, String) {
        guard let smc else { return (false, "AppleSMC unavailable") }
        let (snapshot, error) = readFans()
        guard let snapshot, error == nil, !snapshot.isEmpty else {
            return (false, error ?? "no fans found")
        }

        if !manual {
            return writeAuto(smc: smc, snapshot: snapshot)
        }

        guard targetRPM > 0 else { return (false, "target RPM must be > 0") }
        _ = writePending()

        var expected: [(String, Double)] = []
        for fan in snapshot {
            let c = FanPolicy.fanChars[fan.index]
            let lo = fan.min > 0 ? fan.min : 0
            let hi = fan.max > 0 ? fan.max : Double(fan.max)
            let target = min(max(Double(targetRPM), lo), hi)
            let modeOK = smc.writeByte("F\(c)Md", value: 0x01, explicitSize: 1)
            let targetBytes = FanPolicy.floatLEBytes(Float(target))
            let targetOK = smc.write("F\(c)Tg", bytes: targetBytes, explicitSize: 4)
            if !modeOK || !targetOK {
                NSLog("StaminaHelper: fan %d write failed modeOK=%@ targetOK=%@", fan.index, modeOK ? "yes" : "no", targetOK ? "yes" : "no")
                _ = writeAuto(smc: smc, snapshot: snapshot)
                _ = removePending()
                return (false, "fan \(fan.index) write failed (mode=\(modeOK), target=\(targetOK))")
            }
            expected.append((String(c), target))
        }

        // Accept target readback; FnMd readback differs on some Apple Silicon firmware
        // (target + current speed is the observable proof that the SMC accepted it).
        // Target readback can lag the write by 2-3s on this Tahoe firmware.
        for _ in 0..<40 {
            let (afterOpt, _) = readFans()
            if let after = afterOpt, after.count == expected.count {
                var ok = true
                for pair in expected {
                    let c = pair.0
                    let wanted = pair.1
                    let fan = after.first(where: { item in String(FanPolicy.fanChars[item.index]) == c })
                    if fan == nil || abs(fan!.target - wanted) > 2.0 {
                        ok = false
                        break
                    }
                }
                if ok { return (true, "") }
            }
            usleep(100_000)
        }

        _ = writeAuto(smc: smc, snapshot: snapshot)
        _ = removePending()
        return (false, "fan readback mismatch after manual write")
    }

    private func writeAuto(smc: SMCClient, snapshot: [HelperFanRecord]) -> (Bool, String) {
        var wroteAll = true
        for fan in snapshot {
            let c = FanPolicy.fanChars[fan.index]
            if !smc.writeByte("F\(c)Md", value: 0x00, explicitSize: 1) { wroteAll = false }
        }
        guard wroteAll else { return (false, "fan auto write failed") }

        for _ in 0..<15 {
            let (afterOpt, _) = readFans()
            if let after = afterOpt, !after.contains(where: { $0.forced }) {
                _ = removePending()
                return (true, "")
            }
            usleep(100_000)
        }
        return (false, "fan auto readback mismatch")
    }

    private static func floatLEBytes(_ value: Float) -> [UInt8] {
        let bits = value.bitPattern
        return [UInt8(bits & 0xff), UInt8((bits >> 8) & 0xff), UInt8((bits >> 16) & 0xff), UInt8((bits >> 24) & 0xff)]
    }

    private func writePending() -> Bool {
        do {
            try FileManager.default.createDirectory(at: pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "fan-manual".write(to: pendingURL, atomically: true, encoding: .utf8)
            return true
        } catch { return false }
    }

    @discardableResult
    private func removePending() -> Bool {
        do { try FileManager.default.removeItem(at: pendingURL); return true } catch { return false }
    }
}
