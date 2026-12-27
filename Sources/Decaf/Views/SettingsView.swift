import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedSettingsTab) {
            GeneralSettingsView(model: model)
                .tag(SettingsTab.general)
                .tabItem { Label("General", systemImage: "gearshape") }
            BehaviorSettingsView(model: model)
                .tag(SettingsTab.behavior)
                .tabItem { Label("Behavior", systemImage: "moon.stars") }
            AboutSettingsView()
                .tag(SettingsTab.about)
                .tabItem { Label("About", systemImage: "cup.and.saucer") }
        }
        .frame(width: 580, height: 580)
        .padding(.top, 6)
    }
}

struct GeneralSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Startup") {
                Toggle(
                    "Launch Decaf at login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    )
                )
                if let message = model.loginItemMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(Color.orange)
                    if message.contains("Approve") || message.contains("Login Items") {
                        Button("Open Login Items…") {
                            model.openLoginItemsSettings()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
                Toggle(
                    "Start a session when Decaf launches",
                    isOn: Binding(
                        get: { model.autoStartOnLaunch },
                        set: { model.setAutoStartOnLaunch($0) }
                    )
                )
                Text("Runs every time the app launches, including at login. The default duration is used.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Menu bar") {
                Toggle(
                    "Show remaining time in the menu bar",
                    isOn: Binding(
                        get: { model.showCountdownInMenuBar },
                        set: { model.setShowCountdownInMenuBar($0) }
                    )
                )
            }

            Section("Default session") {
                Picker(
                    "Default duration",
                    selection: Binding(
                        get: { model.defaultDurationID },
                        set: { model.setDefaultDurationID($0) }
                    )
                ) {
                    ForEach(DurationOption.presets) { option in
                        Text(option.displayName).tag(option.id)
                    }
                }
                Text("Used by Start, the menu bar toggle and “start a session when Decaf launches”. Default: Indefinite.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct BehaviorSettingsView: View {
    @ObservedObject var model: AppModel

    private var batterySummary: String? {
        guard let percent = model.batteryPercent else { return nil }
        return "Battery: \(percent)%\(model.isCharging ? " · charging" : model.isOnBattery ? " · on battery" : "")"
    }

    private var lidHelperSummary: String {
        if let available = model.lidHelperAvailable {
            return available ? "Lid helper: running" : "Lid helper: not running"
        }
        return "Lid helper: checking…"
    }

    var body: some View {
        Form {
            Section("Display & lid") {
                Toggle(
                    "Let the display sleep during a session",
                    isOn: Binding(
                        get: { model.allowDisplaySleep },
                        set: { model.setAllowDisplaySleep($0) }
                    )
                )
                Text("Decaf blocks only idle system sleep; the screen keeps its normal display-sleep and lock-screen schedule. Turn this off to keep the display awake like classic Caffeine.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle(
                    "Keep awake with the lid closed",
                    isOn: Binding(
                        get: { model.keepAwakeWithLidClosed },
                        set: { model.setKeepAwakeWithLidClosed($0) }
                    )
                )
                Text("Closing the lid: the screen may sleep and lock, but the Mac stays awake. Decaf never forces the display off, turns it on, or locks the screen.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Image(systemName: model.lidHelperAvailable == true ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(model.lidHelperAvailable == true ? Color.green : Color.orange)
                    Text(lidHelperSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if model.lidHelperInstalling {
                        ProgressView()
                            .controlSize(.small)
                    } else if model.lidHelperAvailable != true {
                        Button("Install lid helper…") {
                            model.installLidHelper()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                if let message = model.lidHelperMessage, model.lidHelperAvailable != true {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(Color.orange)
                }
                Text("One-time administrator approval. The helper is a small root daemon that only toggles the system sleep flag (pmset disablesleep). It never changes display or lock state.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Battery") {
                Toggle(
                    "Stop when the battery is low",
                    isOn: Binding(
                        get: { model.stopAtLowBattery },
                        set: { model.setStopAtLowBattery($0) }
                    )
                )
                if model.stopAtLowBattery {
                    HStack {
                        Text("Stop at")
                        Spacer()
                        Text("\(model.lowBatteryThreshold)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(model.lowBatteryThreshold) },
                            set: { model.setLowBatteryThreshold(Int($0)) }
                        ),
                        in: 5...80,
                        step: 5
                    ) {
                        Text("Low battery threshold")
                    } minimumValueLabel: {
                        Text("5%").font(.caption)
                    } maximumValueLabel: {
                        Text("80%").font(.caption)
                    }
                    if let summary = batterySummary {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("Only applies on battery power and while not charging.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Good to know") {
                Text("• Quit or crash → assertions and the lid helper lease are released automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("• Closing the lid with the lid helper running keeps the Mac awake; screen sleep and lock-screen timing still follow macOS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("• No telemetry, no account, no privileged helper beyond the lid daemon.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutSettingsView: View {
    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 12)
            DecafLogo(size: 86)
            Text("Decaf")
                .font(.system(size: 28, weight: .bold, design: .rounded))
            Text("Version \(DecafVersion.current)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("The screen can rest. The Mac stays awake.")
                .font(.callout)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                Link("GitHub", destination: URL(string: "https://github.com/greatyingzi/decaf")!)
                Text("·").foregroundStyle(.secondary)
                Text("MIT License").foregroundStyle(.secondary)
            }
            Text("Open source · No telemetry · No accounts")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer(minLength: 12)
            Button("Quit Decaf") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}
