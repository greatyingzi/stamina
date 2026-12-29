#if DEBUG
import SwiftUI
import AppKit

/// Preview-only helper: current protocol (wire 3), no XPC, deterministic data.
final class PreviewHelperClient: HelperClient {
    private let reportedVersion: Int?
    private let fanJSON: String = "[{\"index\":0,\"current\":1200,\"min\":1200,\"max\":5779,\"target\":0,\"forced\":false},{\"index\":1,\"current\":1200,\"min\":1200,\"max\":6241,\"target\":0,\"forced\":false}]"

    init(reportedVersion: Int? = 4) {
        self.reportedVersion = reportedVersion
        super.init()
    }

    override func version(completion: @escaping (Int?) -> Void) { completion(reportedVersion) }
    override func ping(completion: @escaping (Bool) -> Void) { completion(true) }
    override func acquire(completion: @escaping (Bool) -> Void) { completion(true) }
    override func release(completion: @escaping (Bool) -> Void) { completion(true) }
    override func acquireChargeLease(completion: @escaping (Bool) -> Void) { completion(true) }
    override func releaseChargeLease(completion: @escaping (Bool) -> Void) { completion(true) }
    override func configureChargeBand(stopPercent: Int, resumePercent: Int, completion: @escaping (Bool) -> Void) { completion(true) }
    override func setChargingAllowed(_ allowed: Bool, completion: @escaping (Bool, String) -> Void) { completion(true, "") }
    override func readChargingInhibited(completion: @escaping (Bool, String) -> Void) { completion(false, "") }
    override func readFans(completion: @escaping (String?) -> Void) { completion(fanJSON) }
    override func setFanMode(manual: Bool, targetRPM: Int, completion: @escaping (Bool, String) -> Void) { completion(true, "") }
}

@MainActor
enum PreviewRenderer {
    static func run(outputDirectory: URL) {
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let suiteName = "com.greatyingzi.stamina.preview"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let shell = AppShell(defaults: defaults, helper: PreviewHelperClient())
        shell.refreshAll()
        shell.awake.refreshSystemState()

        let popoverSize = CGSize(width: StaminaLayout.popoverWidth, height: StaminaLayout.popoverHeight)
        let settingsSize = CGSize(width: StaminaLayout.settingsWidth, height: 920)

        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-awake-idle.png", directory: outputDirectory)

        shell.awake.start(durationID: "1h")
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-awake-timed.png", directory: outputDirectory)
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-awake-dark.png", directory: outputDirectory, scheme: .dark)
        shell.awake.stop()

        shell.selectedModule = .charging
        shell.charge.refreshNow()
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-charging.png", directory: outputDirectory)

        shell.selectedModule = .fans
        shell.fans.refreshNow()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-fans.png", directory: outputDirectory)

        // Helper missing/old: the footer owns the install action on every tab, so a
        // per-tab notice cannot change the height and squeeze the footer.
        let missingShell = AppShell(defaults: defaults, helper: PreviewHelperClient(reportedVersion: nil))
        missingShell.refreshAll()
        missingShell.selectedModule = .charging
        missingShell.charge.refreshNow()
        render(PopoverRootView(shell: missingShell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-charging-helper-missing.png", directory: outputDirectory)
        missingShell.selectedModule = .fans
        missingShell.fans.refreshNow()
        render(PopoverRootView(shell: missingShell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: popoverSize, name: "popover-fans-helper-missing.png", directory: outputDirectory)

        shell.selectedSettingsSection = .general
        render(SettingsView(shell: shell, height: 920).environment(\.staminaSettingsScrollEnabled, false), size: settingsSize, name: "settings-general.png", directory: outputDirectory)
        shell.selectedSettingsSection = .awake
        render(SettingsView(shell: shell, height: 920).environment(\.staminaSettingsScrollEnabled, false), size: settingsSize, name: "settings-awake.png", directory: outputDirectory)
        shell.selectedSettingsSection = .charging
        render(SettingsView(shell: shell, height: 920).environment(\.staminaSettingsScrollEnabled, false), size: settingsSize, name: "settings-charging.png", directory: outputDirectory)
        shell.selectedSettingsSection = .fans
        render(SettingsView(shell: shell, height: 920).environment(\.staminaSettingsScrollEnabled, false), size: settingsSize, name: "settings-fans.png", directory: outputDirectory)
        shell.selectedSettingsSection = .about
        render(SettingsView(shell: shell, height: StaminaLayout.settingsHeight).environment(\.staminaSettingsScrollEnabled, false), size: CGSize(width: StaminaLayout.settingsWidth, height: StaminaLayout.settingsHeight), name: "settings-about.png", directory: outputDirectory)

        // Launch intro keyframes (deterministic times, seconds).
        let introSize = CGSize(width: StaminaLayout.introWidth, height: StaminaLayout.introHeight)
        for (time, name) in [(0.10, "intro-010"), (0.36, "intro-036"), (0.60, "intro-060"), (0.96, "intro-096"), (1.30, "intro-130")] {
            render(LaunchIntroView(fixedTime: time, onFinish: {}), size: introSize, name: "\(name).png", directory: outputDirectory)
        }
    }

    static func renderAppIcon(to url: URL) {
        let view = StaminaAppIcon(size: 1024)
            .frame(width: 1024, height: 1024)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1.0
        renderer.proposedSize = ProposedViewSize(width: 1024, height: 1024)
        guard let nsImage = renderer.nsImage,
              let tiff = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            print("App icon render failed")
            return
        }
        do {
            try png.write(to: url)
            print("rendered \(url.path)")
        } catch {
            print("App icon write failed: \(error)")
        }
    }

    static func render<V: View>(_ view: V, size: CGSize, name: String, directory: URL, scheme: ColorScheme = .light) {
        let content = view.frame(width: size.width, height: size.height).environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2.0
        renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)

        guard let nsImage = renderer.nsImage,
              let tiff = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            print("Preview render failed: \(name)")
            return
        }
        let url = directory.appendingPathComponent(name)
        do {
            try png.write(to: url)
            print("rendered \(url.path)")
        } catch {
            print("Preview write failed for \(name): \(error)")
        }
    }
}

#endif
