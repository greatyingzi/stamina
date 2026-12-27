import SwiftUI
import AppKit

enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case awake
    case charging
    case fans
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .awake: return "Awake"
        case .charging: return "Charging"
        case .fans: return "Fans"
        case .about: return "About"
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape"
        case .awake: return "cup.and.saucer"
        case .charging: return "battery.75"
        case .fans: return "fan"
        case .about: return "info.circle"
        }
    }
}

/// Settings window shell: sidebar + module pages. Replaces the old TabView.
struct SettingsView: View {
    @ObservedObject var shell: AppShell

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            ScrollView {
                currentPage
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 720, height: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                StaminaLogo(size: 26)
                Text("Stamina")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
            }
            .padding(.bottom, 10)

            ForEach(SettingsSection.allCases) { section in
                Button {
                    shell.selectedSettingsSection = section
                    shell.refreshAll()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: section.symbolName)
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 18)
                        Text(section.title)
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                    }
                    .foregroundStyle(shell.selectedSettingsSection == section ? Color.white : Color.primary.opacity(0.8))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(shell.selectedSettingsSection == section ? Color.staminaAccentStrong : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 12)
            Text("Version \(StaminaVersion.current)")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Text(shell.helperNeedsUpdate ? "Helper needs update" : (shell.helperVersion.map { "Helper v\($0)" } ?? "Helper not installed"))
                .font(.system(size: 10.5))
                .foregroundStyle(shell.helperNeedsUpdate ? Color.orange : Color.secondary)
        }
        .padding(14)
        .frame(width: 170)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    @ViewBuilder
    private var currentPage: some View {
        switch shell.selectedSettingsSection {
        case .general: GeneralSettingsPage(shell: shell)
        case .awake: AwakeSettingsPage(shell: shell)
        case .charging: ChargeSettingsPage(shell: shell)
        case .fans: FanSettingsPage(shell: shell)
        case .about: AboutSettingsPage()
        }
    }
}

// MARK: - Helper status row

private struct HelperStatusRow: View {
    @ObservedObject var shell: AppShell

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: shell.helperNeedsUpdate ? "exclamationmark.triangle.fill" : (shell.helperVersion != nil ? "checkmark.seal.fill" : "gear"))
                    .foregroundStyle(shell.helperNeedsUpdate ? Color.orange : (shell.helperVersion != nil ? Color.green : Color.secondary))
                Text(shell.helperNeedsUpdate ? "Helper is missing or needs an update" : (shell.helperVersion.map { "Helper v\($0) is running" } ?? "Helper is not running"))
                    .font(.system(size: 12.5, weight: .medium))
                Spacer()
                Button(shell.helperNeedsUpdate || shell.helperVersion == nil ? "Install helper…" : "Reinstall helper…") {
                    shell.installHelper()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .font(.system(size: 11.5))
            }
            Text("One shared root helper handles keep-awake lid control (pmset), the charge limit (CH0B), and fan control (SMC). It uses one administrator approval; it never locks the screen or turns the display off.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let message = shell.helperInstallMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Color.orange)
            }
        }
    }
}

// MARK: - General

struct GeneralSettingsPage: View {
    @ObservedObject var shell: AppShell

    var body: some View {
        Form {
            Section("Startup") {
                Toggle(
                    "Launch Stamina at login",
                    isOn: Binding(get: { shell.awake.launchAtLogin }, set: { shell.awake.setLaunchAtLogin($0) })
                )
                if let message = shell.awake.loginItemMessage {
                    Text(message).font(.caption).foregroundStyle(Color.orange)
                    if message.contains("Approve") || message.contains("Login Items") {
                        Button("Open Login Items…") { shell.awake.openLoginItemsSettings() }
                            .buttonStyle(.link).font(.caption)
                    }
                }
            }

            Section("Helper") {
                HelperStatusRow(shell: shell)
            }

            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(StaminaVersion.current).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Modules")
                    Spacer()
                    Text("Awake · Charging · Fans").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Awake

struct AwakeSettingsPage: View {
    @ObservedObject var shell: AppShell
    @ObservedObject var model: AwakeModule

    init(shell: AppShell) {
        self.shell = shell
        self.model = shell.awake
    }

    private var batterySummary: String? {
        guard let percent = model.batteryPercent else { return nil }
        return "Battery: \(percent)%\(model.isCharging ? " · charging" : model.isOnBattery ? " · on battery" : "")"
    }

    var body: some View {
        Form {
            Section("Startup & menu bar") {
                Toggle("Start a session when Stamina launches", isOn: Binding(get: { model.autoStartOnLaunch }, set: { model.setAutoStartOnLaunch($0) }))
                Text("Runs every time the app launches, including at login. The default duration is used.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Show remaining time in the menu bar", isOn: Binding(get: { model.showCountdownInMenuBar }, set: { model.setShowCountdownInMenuBar($0) }))
                Picker("Default duration", selection: Binding(get: { model.defaultDurationID }, set: { model.setDefaultDurationID($0) })) {
                    ForEach(DurationOption.presets) { option in
                        Text(option.displayName).tag(option.id)
                    }
                }
            }

            Section("Display & lid") {
                Toggle("Let the display sleep during a session", isOn: Binding(get: { model.allowDisplaySleep }, set: { model.setAllowDisplaySleep($0) }))
                Text("Stamina blocks only idle system sleep; the screen keeps its normal display-sleep and lock-screen schedule. Turn this off to keep the display awake like classic Caffeine.")
                    .font(.caption).foregroundStyle(.secondary)

                Toggle("Keep awake with the lid closed", isOn: Binding(get: { model.keepAwakeWithLidClosed }, set: { model.setKeepAwakeWithLidClosed($0) }))
                Text("Closing the lid: the screen may sleep and lock, but the Mac stays awake. Stamina never forces the display off, turns it on, or locks the screen.")
                    .font(.caption).foregroundStyle(.secondary)

                if model.lidHelperAvailable == false {
                    Text(model.lidHelperMessage ?? "Lid helper is not running.")
                        .font(.caption).foregroundStyle(Color.orange)
                }
            }

            Section("Battery") {
                Toggle("Stop keeping awake when the battery is low", isOn: Binding(get: { model.stopAtLowBattery }, set: { model.setStopAtLowBattery($0) }))
                if model.stopAtLowBattery {
                    HStack {
                        Text("Stop at")
                        Spacer()
                        Text("\(model.lowBatteryThreshold)%").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(get: { Double(model.lowBatteryThreshold) }, set: { model.setLowBatteryThreshold(Int($0)) }), in: 5...80, step: 5)
                    if let summary = batterySummary {
                        Text(summary).font(.caption).foregroundStyle(.secondary)
                    }
                    Text("Only applies on battery power and while not charging.").font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Good to know") {
                Text("• Quit or crash → assertions and the lid helper lease are released automatically.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("• Closing the lid with the lid helper running keeps the Mac awake; screen sleep and lock-screen timing still follow macOS.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("• No telemetry, no account.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Charging

struct ChargeSettingsPage: View {
    @ObservedObject var shell: AppShell
    @ObservedObject var model: ChargeModule

    init(shell: AppShell) {
        self.shell = shell
        self.model = shell.charge
    }

    var body: some View {
        Form {
            Section("Charge limit") {
                Toggle("Limit charging", isOn: Binding(get: { model.enabled }, set: { model.setEnabled($0) }))
                Text("Keep the battery in a healthy band while plugged in. Core only: no discharge, calibration, health report or sailing.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Battery band") {
                Picker("Stop charging at", selection: Binding(get: { model.stopPercent }, set: { model.setStopPercent($0) })) {
                    ForEach(Array(stride(from: 50, through: 95, by: 5)), id: \.self) { value in
                        Text("\(value)%").tag(value)
                    }
                }
                Picker("Resume charging below", selection: Binding(get: { model.resumePercent }, set: { model.setResumePercent($0) })) {
                    ForEach(Array(stride(from: 40, through: max(40, model.stopPercent - 5), by: 5)), id: \.self) { value in
                        Text("\(value)%").tag(value)
                    }
                }
                Text("Only applies on AC power. Quitting Stamina or losing the helper restores normal charging.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Status") {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.battery").foregroundStyle(Color.staminaCaramel)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.statusTitle).font(.system(size: 13, weight: .medium))
                        Text(model.statusDetail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let percent = model.batteryPercent {
                        Text("\(percent)%").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                if let message = model.helperMessage {
                    Text(message).font(.caption).foregroundStyle(Color.orange)
                }
                if model.alDenteRunning {
                    Text("AlDente is running — turn off its charge limit or quit it. Only one app should write CH0B.")
                        .font(.caption).foregroundStyle(Color.orange)
                }
            }

            Section("Helper") {
                HelperStatusRow(shell: shell)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Fans

struct FanSettingsPage: View {
    @ObservedObject var shell: AppShell
    @ObservedObject var model: FanModule
    @State private var target: Double = 3000

    init(shell: AppShell) {
        self.shell = shell
        self.model = shell.fans
    }

    var body: some View {
        Form {
            Section("Fans") {
                if model.fans.isEmpty {
                    Text(model.helperReady ? "Reading fans…" : "Fan data unavailable")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(model.fans) { fan in
                        HStack {
                            Text("Fan \(fan.index + 1)")
                            Spacer()
                            Text("\(Int(fan.current)) rpm · \((model.mode == .manual || fan.forced) ? "Manual" : "Auto")")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("Range: \(model.rangeText)").font(.caption).foregroundStyle(.secondary)
                }
                if let error = model.errorMessage {
                    Text(error).font(.caption).foregroundStyle(Color.orange)
                }
            }

            Section("Control") {
                HStack(spacing: 8) {
                    Button("Auto (system control)") { model.applyAuto() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(!model.helperReady || model.busy)
                    Spacer()
                    Text(model.mode == .manual ? "Manual" : "Auto")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(model.mode == .manual ? Color.staminaAccentStrong : .secondary)
                }

                HStack {
                    Text("Manual target RPM")
                    Spacer()
                    Text("\(model.targetRPM) rpm").monospacedDigit().foregroundStyle(Color.staminaAccentStrong)
                }
                StaminaSlider(
                    value: Binding(
                        get: { Double(model.targetRPM) },
                        set: { model.setTargetRPM(Int($0.rounded())) }
                    ),
                    range: (model.fans.isEmpty ? 1200.0 : model.minAllRPM)...max(model.fans.isEmpty ? 6000.0 : model.minAllRPM + 100, model.fans.isEmpty ? 6000.0 : model.maxAllRPM),
                    step: 50
                )
                .disabled(!model.helperReady || model.fans.isEmpty || model.busy)

                HStack {
                    Spacer()
                    Button(model.busy ? "Setting…" : "Set RPM") { model.applyManualTarget() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.staminaAccentStrong)
                        .controlSize(.small)
                        .disabled(!model.helperReady || model.fans.isEmpty || model.busy)
                }
                Text("Core only: live RPM + Auto/manual target RPM. No temperature charts, presets or curves. Quitting Stamina returns the fans to system Auto.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Helper") {
                HelperStatusRow(shell: shell)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About

struct AboutSettingsPage: View {
    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 20)
            StaminaLogo(size: 88)
            Text("Stamina")
                .font(.system(size: 28, weight: .bold, design: .rounded))
            Text("Version \(StaminaVersion.current)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("Keep your Mac going the long haul.")
                .font(.callout)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                Link("GitHub", destination: URL(string: "https://github.com/greatyingzi/stamina")!)
                Text("·").foregroundStyle(.secondary)
                Text("MIT License").foregroundStyle(.secondary)
            }
            Text("Open source · No telemetry · No accounts")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 20)
            Button("Quit Stamina") { NSApp.terminate(nil) }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
    }
}
