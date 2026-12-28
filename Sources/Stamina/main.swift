import AppKit
import Foundation
import SwiftUI
import ServiceManagement

let arguments = CommandLine.arguments

if let index = arguments.firstIndex(of: "--external-guardian"), index + 2 < arguments.count,
   let parent = Int32(arguments[index + 1]), let display = UInt32(arguments[index + 2]) {
    ExternalDisplayGuardian.run(parentPID: parent, displayID: display)
    exit(0)
}

if let index = arguments.firstIndex(of: "--ui-helper"), index + 1 < arguments.count {
    let mode = arguments[index + 1]
    let value = index + 2 < arguments.count ? arguments[index + 2] : ""
    Task { @MainActor in
        UIFrontend.run(mode: mode, value: value)
        exit(0)
    }
    RunLoop.main.run()
}

if arguments.contains("--version") {
    print("Stamina \(StaminaVersion.current)")
    exit(0)
}

if let index = arguments.firstIndex(of: "--command"), index + 1 < arguments.count {
    let command = arguments[index + 1]
    let parts = command.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
    var components = URLComponents()
    components.scheme = "stamina"
    components.host = parts.first?.lowercased() ?? ""
    if parts.count > 1 {
        let argument = parts[1]
        switch components.host {
        case "start":
            components.queryItems = [URLQueryItem(name: "duration", value: argument)]
        case "settings":
            components.queryItems = [URLQueryItem(name: "tab", value: argument)]
        case "display", "lid", "external":
            components.queryItems = [URLQueryItem(name: "value", value: argument)]
        default:
            break
        }
    }
    if let url = components.url {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = [url.absoluteString]
        try? process.run()
        process.waitUntilExit()
    }
    exit(0)
}

if arguments.contains("--diagnose") {
    Task { @MainActor in
        let model = AwakeModule()
        print("bundle: \(Bundle.main.bundleIdentifier ?? "nil")")
        print("SMAppService.mainApp.status: \(SMAppService.mainApp.status.rawValue)")
        print("launchAtLogin: \(model.launchAtLogin)")
        print("loginItemMessage: \(model.loginItemMessage ?? "nil")")
        print("launchAtLoginPreference: \(UserDefaults.standard.object(forKey: "launchAtLoginPreference") ?? "nil")")
        print("autoStartOnLaunch: \(model.autoStartOnLaunch)")
        print("defaultDurationID: \(model.defaultDurationID)")
        print("allowDisplaySleep: \(model.allowDisplaySleep)")
        print("keepAwakeWithLidClosed: \(model.keepAwakeWithLidClosed)")
        print("showCountdownInMenuBar: \(model.showCountdownInMenuBar)")
        print("stopAtLowBattery: \(model.stopAtLowBattery), threshold: \(model.lowBatteryThreshold)")
        print("lidHelperInstalledFile: \(LidHelperInstaller.isPlistInstalled)")
        exit(0)
    }
    RunLoop.main.run()
}

#if DEBUG
if arguments.contains("--selftest") {
    Task { @MainActor in
        let failures = SelfTests.run()
        exit(failures == 0 ? 0 : 1)
    }
    RunLoop.main.run()
}

if let index = arguments.firstIndex(of: "--render-app-icon") {
    let path = index + 1 < arguments.count ? arguments[index + 1] : "./AppIcon-1024.png"
    Task { @MainActor in
        PreviewRenderer.renderAppIcon(to: URL(fileURLWithPath: path))
        exit(0)
    }
    RunLoop.main.run()
}

if let index = arguments.firstIndex(of: "--render-preview") {
    let directory = index + 1 < arguments.count ? arguments[index + 1] : "./preview"
    Task { @MainActor in
        PreviewRenderer.run(outputDirectory: URL(fileURLWithPath: directory))
        exit(0)
    }
    RunLoop.main.run()
}

#endif

#if !DEBUG
if arguments.contains("--selftest") || arguments.contains("--render-preview") || arguments.contains("--render-app-icon") {
    print("Preview/self-test modes are available in debug builds only.")
    exit(0)
}
#endif

MainActor.assumeIsolated {
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: StaminaConstants.bundleIdentifier)
        .filter { $0.processIdentifier != getpid() }
    if !others.isEmpty {
        exit(0)
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
    exit(0)
}
RunLoop.main.run()
