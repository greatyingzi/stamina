import SwiftUI
import AppKit

final class PreviewLidController: LidAwakeControlling {
    var available: Bool

    init(available: Bool = true) {
        self.available = available
    }

    func acquire(completion: @escaping (Bool) -> Void) {
        completion(available)
    }

    func release(completion: @escaping (Bool) -> Void) {
        completion(true)
    }

    func ping(completion: @escaping (Bool) -> Void) {
        completion(available)
    }
}

@MainActor
enum PreviewRenderer {
    static func run(outputDirectory: URL) {
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let suiteName = "com.greatyingzi.decaf.preview"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let model = AppModel(defaults: defaults, lidController: PreviewLidController(available: true))
        model.refreshLidHelperStatus()

        render(
            MenuBarView(model: model, onOpenSettings: {}, onQuit: {}),
            size: CGSize(width: 336, height: 444),
            name: "menu-idle.png",
            directory: outputDirectory
        )

        model.start(durationID: "1h")
        render(
            MenuBarView(model: model, onOpenSettings: {}, onQuit: {}),
            size: CGSize(width: 336, height: 444),
            name: "menu-active-timed.png",
            directory: outputDirectory
        )
        model.stop()

        model.start()
        render(
            MenuBarView(model: model, onOpenSettings: {}, onQuit: {}),
            size: CGSize(width: 336, height: 444),
            name: "menu-active-indefinite.png",
            directory: outputDirectory
        )
        model.stop()
    }

    static func render<V: View>(
        _ view: V,
        size: CGSize,
        name: String,
        directory: URL
    ) {
        let content = view
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, .light)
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
