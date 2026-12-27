import Foundation

// MARK: - Charge limit (AppleSMC CH0B)

/// Apple Silicon charging inhibit: CH0B = 0x00 allows charging, 0x02 inhibits it.
/// Mirrors AlDente's Helper.swift behavior, with a readback check and journal.
final class ChargePolicy {
    let pendingURL: URL
    private let smc: SMCClient?

    init(
        smc: SMCClient?,
        pendingURL: URL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["STAMINA_HELPER_CHARGE_PENDING"] ?? StaminaHelperConstants.chargePendingPath)
    ) {
        self.smc = smc
        self.pendingURL = pendingURL
    }

    var hasPendingRestore: Bool {
        FileManager.default.fileExists(atPath: pendingURL.path)
    }

    /// Returns (ok, errorMessage).
    func setAllowed(_ allowed: Bool) -> (Bool, String) {
        guard let smc else { return (false, "AppleSMC unavailable") }
        if !allowed { _ = writePending() }

        let value: UInt8 = allowed ? 0x00 : 0x02
        let wrote = smc.writeByte("CH0B", value: value, explicitSize: 1)
        var verified = false
        if wrote {
            for _ in 0..<10 {
                if let readback = smc.readByte("CH0B", explicitSize: 1) {
                    if allowed ? (readback == 0) : (readback != 0) {
                        verified = true
                        break
                    }
                }
                usleep(50_000)
            }
        }

        if verified {
            if allowed { _ = removePending() }
            return (true, "")
        }

        // Rollback to the harmless state (charging allowed) if the write failed.
        _ = smc.writeByte("CH0B", value: 0x00, explicitSize: 1)
        _ = removePending()
        return (false, "CH0B write/readback failed (wrote=\(wrote), allowed=\(allowed))")
    }

    func restorePendingIfNeeded() -> Bool {
        guard hasPendingRestore else { return true }
        let result = setAllowed(true)
        return result.0
    }

    func readInhibited() -> (inhibited: Bool, ok: Bool, error: String) {
        guard let smc else { return (false, false, "AppleSMC unavailable") }
        guard let value = smc.readByte("CH0B", explicitSize: 1) else {
            return (false, false, "CH0B read failed")
        }
        return (value != 0, true, "")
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
                _ = writeAuto(smc: smc, snapshot: snapshot)
                _ = removePending()
                return (false, "fan \(fan.index) write failed")
            }
            expected.append((String(c), target))
        }

        // Poll for readback (target + mode). The SMC applies target speed a little later.
        for _ in 0..<15 {
            let (afterOpt, _) = readFans()
            if let after = afterOpt, after.count == expected.count {
                var ok = true
                for (index, pair) in expected.enumerated() {
                    let c = pair.0
                    let wanted = pair.1
                    let fan = after.first(where: { "F\(FanPolicy.fanChars[$0.index])" == c })
                    if fan == nil || !fan!.forced || abs(fan!.target - wanted) > 2.0 {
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
