import SwiftUI
import AppKit

/// Preview-only helper: current protocol, no XPC, deterministic data.
final class PreviewHelperClient: HelperClient {
    private let fanJSON: String = "[{\"index\":0,\"current\":1200,\"min\":1200,\"max\":5779,\"target\":0,\"forced\":false},{\"index\":1,\"current\":1200,\"min\":1200,\"max\":6241,\"target\":0,\"forced\":false}]"

    override func version(completion: @escaping (Int?) -> Void) { completion(2) }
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

        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: CGSize(width: 336, height: 440), name: "popover-awake-idle.png", directory: outputDirectory)

        shell.awake.start(durationID: "1h")
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: CGSize(width: 336, height: 440), name: "popover-awake-timed.png", directory: outputDirectory)
        shell.awake.stop()

        shell.selectedModule = .charging
        shell.charge.refreshNow()
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: CGSize(width: 336, height: 440), name: "popover-charging.png", directory: outputDirectory)

        shell.selectedModule = .fans
        shell.fans.refreshNow()
        // give the async fake helper a moment to deliver its reply
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        render(PopoverRootView(shell: shell, onOpenSettings: {}, onInstallHelper: {}, onQuit: {}), size: CGSize(width: 336, height: 440), name: "popover-fans.png", directory: outputDirectory)

        shell.selectedSettingsSection = .awake
        render(SettingsView(shell: shell), size: CGSize(width: 720, height: 560), name: "settings-awake.png", directory: outputDirectory)
        shell.selectedSettingsSection = .charging
        render(SettingsView(shell: shell), size: CGSize(width: 720, height: 560), name: "settings-charging.png", directory: outputDirectory)
        shell.selectedSettingsSection = .fans
        render(SettingsView(shell: shell), size: CGSize(width: 720, height: 560), name: "settings-fans.png", directory: outputDirectory)
    }

    static func render<V: View>(_ view: V, size: CGSize, name: String, directory: URL) {
        let content = view.frame(width: size.width, height: size.height).environment(\.colorScheme, .light)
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
