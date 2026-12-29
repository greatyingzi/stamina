#if DEBUG
import Foundation

final class SelfTestLidController: LidAwakeControlling {
    var acquireCalls = 0
    var releaseCalls = 0
    var acquireResult = true
    var available = true

    func acquire(completion: @escaping (Bool) -> Void) {
        acquireCalls += 1
        completion(acquireResult)
    }

    func release(completion: @escaping (Bool) -> Void) {
        releaseCalls += 1
        completion(true)
    }

    func ping(completion: @escaping (Bool) -> Void) {
        completion(available)
    }
}

@MainActor
enum SelfTests {
    private static var failures = 0

    private static func check(_ condition: Bool, _ message: String) {
        if condition {
            print("ok   \(message)")
        } else {
            failures += 1
            print("FAIL \(message)")
        }
    }

    static func run() -> Int {
        failures = 0
        print("Stamina self-tests")

        check(DurationOption.formatCountdown(0) == "0s", "countdown 0s")
        check(DurationOption.formatCountdown(59) == "59s", "countdown 59s")
        check(DurationOption.formatCountdown(60) == "1m", "countdown 1m")
        check(DurationOption.formatCountdown(3600) == "1h", "countdown 1h")
        check(DurationOption.formatCountdown(3660) == "1h 1m", "countdown 1h 1m")
        check(DurationOption.formatCountdown(86400) == "1d", "countdown 1d")
        check(DurationOption.option(for: "not-a-preset").id == "indefinite", "unknown duration falls back to indefinite")

        if let payload = UIBridge.commandPayload("fans.applyManualTarget", ["value": 3000]),
           let command = UIBridge.command(from: ["payload": payload]) {
            check(command.name == "fans.applyManualTarget" && (command.args["value"] as? Int) == 3000,
                  "UI bridge command payload round-trip")
        } else {
            check(false, "UI bridge command payload round-trip")
        }
        if let payload = UIBridge.commandPayload("ui.open-settings", ["module": "fans"]),
           let command = UIBridge.command(from: ["payload": payload]) {
            check(command.name == "ui.open-settings" && (command.args["module"] as? String) == "fans",
                  "UI bridge open-settings payload round-trip")
        } else {
            check(false, "UI bridge open-settings payload round-trip")
        }

        let suiteName = "com.greatyingzi.stamina.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let lid = SelfTestLidController()
        let model = AwakeModule(defaults: defaults, lidController: lid)

        check(model.allowDisplaySleep, "default: display may sleep")
        check(model.showCountdownInMenuBar, "default: menu bar countdown")
        check(model.autoStartOnLaunch, "default: auto start on launch")
        check(model.defaultDurationID == "indefinite", "default: indefinite duration")
        check(model.stopAtLowBattery && model.lowBatteryThreshold == 20, "default: stop at 20% battery")
        check(model.keepAwakeWithLidClosed, "default: lid awake")
        check(!model.isActive, "default: idle")

        model.start()
        check(model.isActive && model.endDate == nil && model.remainingSeconds == nil, "start default is indefinite")
        check(model.activeAssertionCount == 2, "idle + lid assertions while default session is active (got \(model.activeAssertionCount))")
        check(lid.acquireCalls == 1 && model.lidLeaseActive, "lid helper lease acquired")

        model.setAllowDisplaySleep(false)
        check(model.activeAssertionCount == 3, "display assertion added in Caffeine mode")
        model.setAllowDisplaySleep(true)
        check(model.activeAssertionCount == 2, "display assertion removed")

        model.setKeepAwakeWithLidClosed(false)
        check(model.activeAssertionCount == 1, "lid assertion removed when lid awake is off")
        check(lid.releaseCalls >= 1 && !model.lidLeaseActive, "lid lease released when lid awake is off")
        model.setKeepAwakeWithLidClosed(true)
        check(model.activeAssertionCount == 2 && lid.acquireCalls == 2 && model.lidLeaseActive, "lid lease re-acquired")

        model.stop()
        check(!model.isActive && model.activeAssertionCount == 0, "stop releases all assertions")
        check(lid.releaseCalls >= 2 && !model.lidLeaseActive, "stop releases the lid lease")

        model.start(durationID: "1h")
        check(model.activeDurationID == "1h" && model.remainingSeconds == 3600 && model.endDate != nil, "timed session")
        model.stop()

        model.setDefaultDurationID("2h")
        model.setLowBatteryThreshold(99)
        check(model.defaultDurationID == "2h" && model.lowBatteryThreshold == 80, "settings update and clamp")
        model.setLowBatteryThreshold(2)
        check(model.lowBatteryThreshold == 5, "low threshold clamp")

        lid.available = false
        model.refreshLidHelperStatus()
        check(model.lidHelperAvailable == false && model.lidHelperMessage == "Lid helper is not running.", "helper ping failure surfaced")
        lid.available = true
        model.refreshLidHelperStatus()
        check(model.lidHelperAvailable == true && model.lidHelperMessage == nil, "helper ping success")

        // Assertion controller matrix (independent of AwakeModule).
        let controller = SleepAssertionController()
        controller.activate(allowDisplaySleep: true, preventLidSleep: false)
        check(controller.count == 1, "assertion matrix: idle only")
        controller.activate(allowDisplaySleep: true, preventLidSleep: true)
        check(controller.count == 2, "assertion matrix: idle + lid")
        controller.activate(allowDisplaySleep: false, preventLidSleep: true)
        check(controller.count == 3, "assertion matrix: idle + lid + display")
        controller.release()
        check(controller.count == 0, "assertion matrix: released")

        // Lid policy journal with a fake pmset runner.
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("stamina-selftest-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        var commands: [String] = []
        let policy = LidSleepPolicy(pendingURL: tempDir.appendingPathComponent("pending"), runPmset: { disabled in
            commands.append(disabled ? "1" : "0")
            return true
        })
        check(policy.enable() && policy.hasPendingRestore && commands == ["1"], "policy enable writes journal then sets 1")
        check(policy.disable() && !policy.hasPendingRestore && commands == ["1", "0"], "policy disable clears journal")
        try? "lid-awake".write(to: tempDir.appendingPathComponent("pending"), atomically: true, encoding: .utf8)
        check(policy.restorePendingIfNeeded() && !policy.hasPendingRestore && commands == ["1", "0", "0"], "policy restores pending lease at startup")
        let failingPolicy = LidSleepPolicy(pendingURL: tempDir.appendingPathComponent("pending"), runPmset: { _ in false })
        check(!failingPolicy.enable() && !failingPolicy.hasPendingRestore, "failed enable leaves no pending journal")

        // Charge-limit hysteresis (85 stop / 80 resume).
        check(ChargeModule.nextAllowed(currentAllowed: true, percent: 84, stop: 85, resume: 80), "charge: 84% < stop 85 stays allowed")
        check(!ChargeModule.nextAllowed(currentAllowed: true, percent: 85, stop: 85, resume: 80), "charge: at stop 85% inhibit")
        check(!ChargeModule.nextAllowed(currentAllowed: false, percent: 81, stop: 85, resume: 80), "charge: 81% > resume 80 stays inhibited")
        check(ChargeModule.nextAllowed(currentAllowed: false, percent: 80, stop: 85, resume: 80), "charge: at resume 80% allow")
        check(!ChargeModule.nextAllowed(currentAllowed: false, percent: 82, stop: 85, resume: 80), "charge: 82% in band keeps inhibited state (hysteresis)")
        check(ChargeModule.nextAllowed(currentAllowed: true, percent: 82, stop: 85, resume: 80), "charge: 82% in band keeps allowed state (hysteresis)")
        check(ChargeModule.isDischargeUnsupported("CH0I not available"), "charge: CH0I unavailable is a capability limit, not an error")
        check(!ChargeModule.isDischargeUnsupported("CH0I write failed"), "charge: CH0I write failure is a real error")

        // Module defaults with a preview helper (no XPC).
        let moduleSuiteName = "com.greatyingzi.stamina.selftest-\(UUID().uuidString)"
        if let defaults = UserDefaults(suiteName: moduleSuiteName) {
            defaults.removePersistentDomain(forName: moduleSuiteName)
            let charge = ChargeModule(defaults: defaults, helper: PreviewHelperClient())
            check(charge.enabled, "charge default: limit ON")
            check(charge.stopPercent == 85 && charge.resumePercent == 80, "charge default: 85 stop / 80 resume")
            charge.setStopPercent(80)
            check(charge.stopPercent == 80 && charge.resumePercent == 75, "charge threshold change adjusts resume")
            charge.setEnabled(false)
            check(!charge.enabled && charge.status == ChargeModule.Status.off, "charge disable turns limit off")
            let fanModule = FanModule(defaults: defaults, helper: PreviewHelperClient())
            check(fanModule.mode == FanModule.Mode.auto, "fans default: Auto")
            defaults.removePersistentDomain(forName: moduleSuiteName)
        }

        print(failures == 0 ? "ALL SELF-TESTS PASSED" : "\(failures) SELF-TEST(S) FAILED")
        return failures
    }
}

#endif
