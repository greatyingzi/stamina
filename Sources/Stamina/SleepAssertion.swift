import Foundation
import IOKit.pwr_mgt

/// Wraps IOPMAssertion IDs so the lifetime of every "don't sleep" claim is explicit.
final class SleepAssertionController {
    private var ids: [IOPMAssertionID] = []
    private let idleSystemType = "PreventUserIdleSystemSleep"
    private let idleDisplayType = "PreventUserIdleDisplaySleep"
    private let systemSleepType = "PreventSystemSleep"

    var count: Int { ids.count }

    /// - allowDisplaySleep: creates only idle-system protection when true; adds an idle-display
    ///   assertion in classic Caffeine mode.
    /// - preventLidSleep: adds the (AC-only) PreventSystemSleep assertion as a belt-and-braces
    ///   fallback. Lid-close protection on battery is provided by the privileged lid helper.
    func activate(allowDisplaySleep: Bool, preventLidSleep: Bool) {
        release()
        createAssertion(idleSystemType, reason: "Stamina is keeping the Mac awake")
        if preventLidSleep {
            createAssertion(systemSleepType, reason: "Stamina keeps the Mac awake while the lid is closed")
        }
        if !allowDisplaySleep {
            createAssertion(idleDisplayType, reason: "Stamina is keeping the display awake")
        }
    }

    func release() {
        for id in ids {
            IOPMAssertionRelease(id)
        }
        ids.removeAll()
    }

    private func createAssertion(_ type: String, reason: String) {
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &id)
        if result == kIOReturnSuccess {
            ids.append(id)
        }
    }
}
