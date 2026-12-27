import Foundation
import IOKit.ps

struct BatteryState {
    let percent: Int
    let charging: Bool
    let onBattery: Bool
}

enum BatteryReader {
    static func read() -> BatteryState? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else { continue }
            let type = description["Type"] as? String ?? ""
            guard type == "InternalBattery" || type.isEmpty else { continue }
            let raw = description["Current Capacity"] as? Int ?? 0
            let maxCapacity = description["Max Capacity"] as? Int ?? 100
            let percent: Int
            if maxCapacity > 0 && raw <= maxCapacity {
                percent = Int((Double(raw) / Double(maxCapacity) * 100.0).rounded())
            } else {
                percent = raw
            }
            let state = description["Power Source State"] as? String ?? ""
            return BatteryState(percent: min(100, max(0, percent)), charging: description["Is Charging"] as? Bool ?? false, onBattery: state == "Battery Power")
        }
        return nil
    }
}
