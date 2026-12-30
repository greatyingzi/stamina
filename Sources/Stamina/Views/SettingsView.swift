import SwiftUI
import AppKit

private struct StaminaSettingsScrollKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var staminaSettingsScrollEnabled: Bool {
        get { self[StaminaSettingsScrollKey.self] }
        set { self[StaminaSettingsScrollKey.self] = newValue }
    }
}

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
        case .awake: return "sun.max"
        case .charging: return "battery.75"
        case .fans: return "fan"
        case .about: return "info.circle"
        }
    }
}

/// Settings shell: fixed sidebar + fixed divider + one shared page layout.
/// Every page has the same outer insets and header position, so switching tabs
/// never reflows the sidebar, header or card edges.
struct SettingsView: View {
    @ObservedObject var shell: AppShell
    var height: CGFloat = StaminaLayout.settingsHeight
    @Namespace private var sidebarNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: StaminaLayout.sidebarWidth)
            Rectangle()
                .fill(Color.staminaBorder)
                .frame(width: 1)
            ZStack(alignment: .topLeading) {
                currentPage
                    .id(shell.selectedSettingsSection)
                    .transition(
                        reduceMotion ? .opacity :
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: 8)),
                            removal: .opacity.combined(with: .offset(y: -4))
                        )
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .staminaAnimation(StaminaMotion.page, value: shell.selectedSettingsSection)
        }
        .frame(width: StaminaLayout.settingsWidth, height: height)
        .background(Color.staminaCanvas)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                StaminaLogo(size: 28)
                Text("Stamina")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.staminaTextPrimary)
            }
            .padding(.bottom, 20)

            VStack(spacing: 4) {
                ForEach(SettingsSection.allCases) { section in
                    let selected = shell.selectedSettingsSection == section
                    Button {
                        shell.selectedSettingsSection = section
                        shell.refreshAll()
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: section.symbolName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .frame(width: 18)
                                .foregroundStyle(selected ? Color.staminaAccent : Color.staminaTextMuted)
                            Text(section.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(selected ? Color.white : Color.staminaTextSecondary)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.staminaInk)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Color.staminaAccent.opacity(0.22), lineWidth: 1)
                                )
                                .matchedGeometryEffect(id: "settings.sidebar.pill", in: sidebarNamespace)
                        }
                    }
                }
            }
            .staminaAnimation(StaminaMotion.tab, value: shell.selectedSettingsSection)

            Spacer(minLength: 14)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(sidebarDotColor)
                        .frame(width: 6, height: 6)
                    Text(sidebarHelperText)
                        .font(.system(size: 10.5))
                        .foregroundStyle(shell.helperNeedsUpdate ? Color.staminaWarning : Color.staminaTextSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Text("Version \(StaminaVersion.current)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.staminaTextMuted)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color.staminaRecessed.opacity(0.55))
    }

    private var sidebarDotColor: Color {
        if shell.helperNeedsUpdate || shell.helperVersion == nil { return .staminaWarning }
        return .staminaAccentStrong
    }

    private var sidebarHelperText: String {
        if shell.helperNeedsUpdate || shell.helperVersion == nil { return "Helper needs an update" }
        return "Helper v\(shell.helperVersion ?? 0) · running"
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

// MARK: - Page shell

struct SettingsPageLayout<Content: View>: View {
    let kicker: String
    let title: String
    let subtitle: String
    let content: Content
    @Environment(\.staminaSettingsScrollEnabled) private var scrollEnabled

    init(kicker: String, title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.kicker = kicker
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            pageHeader
                .padding(.bottom, 16)
            if scrollEnabled {
                ScrollView(.vertical, showsIndicators: false) {
                    contentStack
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                contentStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(.horizontal, StaminaLayout.pageHorizontalInset)
        .padding(.top, StaminaLayout.pageTopInset)
        .padding(.bottom, StaminaLayout.pageBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var contentStack: some View {
        VStack(alignment: .leading, spacing: 16) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(kicker.uppercased())
                .font(StaminaFonts.kicker)
                .tracking(1.0)
                .foregroundStyle(Color.staminaTextMuted)
            Text(title)
                .font(StaminaFonts.pageTitle)
                .foregroundStyle(Color.staminaTextPrimary)
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(Color.staminaTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            StaminaSectionLabel(title: title)
            content
        }
    }
}

// MARK: - Helper card

struct HelperCard: View {
    @ObservedObject var shell: AppShell

    private var needsUpdate: Bool { shell.helperNeedsUpdate || shell.helperVersion == nil }
    private var title: String {
        if needsUpdate { return "Helper needs an update" }
        return "Helper v\(shell.helperVersion ?? 0) is running"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: needsUpdate ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(needsUpdate ? Color.staminaWarning : Color.staminaAccentStrong)
                    .frame(width: 22)
                Text(title)
                    .font(StaminaFonts.rowTitle)
                    .foregroundStyle(Color.staminaTextPrimary)
                Spacer(minLength: 6)
                Button(needsUpdate ? "Install helper…" : "Reinstall helper…") {
                    shell.installHelper()
                }
                .buttonStyle(StaminaSecondaryButtonStyle())
            }
            if let message = shell.helperInstallMessage, !message.isEmpty {
                StaminaNotice(text: message, tint: .staminaError)
            }
            StaminaBulletRow(text: "One shared root helper handles keep-awake lid control (pmset), the charge limit (SMC) and fan control (SMC).")
            StaminaBulletRow(text: "It uses one administrator approval. It never locks the screen, turns the display on or off, or changes display sleep.")
        }
        .staminaCard(padding: 13)
    }
}

// MARK: - General

struct GeneralSettingsPage: View {
    @ObservedObject var shell: AppShell

    var body: some View {
        SettingsPageLayout(kicker: "General", title: "Stamina", subtitle: "App-wide behavior and the shared helper.") {
            SettingsGroup("Startup") {
                StaminaToggleRow(
                    icon: "power",
                    title: "Launch Stamina at login",
                    detail: "Start quietly at login; menu bar only, no Dock icon.",
                    label: "Launch Stamina at login",
                    isOn: Binding(get: { shell.awake.launchAtLogin }, set: { shell.awake.setLaunchAtLogin($0) })
                )
                if let message = shell.awake.loginItemMessage, !message.isEmpty {
                    StaminaNotice(text: message, tint: .staminaWarning, actionTitle: (message.contains("Approve") || message.contains("Login Items")) ? "Open Login Items…" : nil) {
                        shell.awake.openLoginItemsSettings()
                    }
                }
            }

            SettingsGroup("Helper") {
                HelperCard(shell: shell)
            }

            SettingsGroup("At a glance") {
                StaminaInfoRow(icon: "tag.fill", title: "Version", value: StaminaVersion.current)
                StaminaInfoRow(icon: "square.stack.3d.up.fill", title: "Modules", value: "Awake · Charging · Fans")
                StaminaInfoRow(icon: "internaldrive.fill", title: "Footprint", value: "551 KB zip · 1.1 MB app · 154 KB helper")
                StaminaInfoRow(icon: "wifi.slash", title: "Network", value: "None · no telemetry")
            }
        }
    }
}

// MARK: - Awake

struct AwakeSettingsPage: View {
    @ObservedObject var shell: AppShell
    @ObservedObject var model: AwakeModule
    @ObservedObject var externalDisplay: ExternalDisplayMode

    init(shell: AppShell) {
        self.shell = shell
        self.model = shell.awake
        self.externalDisplay = shell.externalDisplay
    }

    private var batterySummary: String? {
        guard let percent = model.batteryPercent else { return nil }
        return "Battery: \(percent)%\(model.isCharging ? " · charging" : model.isOnBattery ? " · on battery" : "")"
    }

    var body: some View {
        SettingsPageLayout(kicker: "Module", title: "Awake", subtitle: "Keep running while the screen can rest.") {
            SettingsGroup("Startup & menu bar") {
                StaminaToggleRow(
                    icon: "play.circle.fill",
                    title: "Start a session when Stamina launches",
                    detail: "Every launch, including login. Uses the default duration.",
                    label: "Start a session when Stamina launches",
                    isOn: Binding(get: { model.autoStartOnLaunch }, set: { model.setAutoStartOnLaunch($0) })
                )
                StaminaToggleRow(
                    icon: "timer",
                    title: "Show remaining time in the menu bar",
                    detail: "Countdown next to the Stamina mark.",
                    label: "Show remaining time in the menu bar",
                    isOn: Binding(get: { model.showCountdownInMenuBar }, set: { model.setShowCountdownInMenuBar($0) })
                )
                VStack(alignment: .leading, spacing: 8) {
                    StaminaSectionLabel(title: "Default duration")
                    DurationChipRow(selectedID: model.defaultDurationID) { model.setDefaultDurationID($0) }
                }
                .staminaCard(padding: 11, radius: 14)
            }

            SettingsGroup("Display & lid") {
                StaminaToggleRow(
                    icon: "moon.fill",
                    title: "Let the display sleep during a session",
                    detail: "Screen may dim, lock and sleep; macOS decides.",
                    label: "Let the display sleep during a session",
                    isOn: Binding(get: { model.allowDisplaySleep }, set: { model.setAllowDisplaySleep($0) })
                )
                StaminaToggleRow(
                    icon: "laptopcomputer",
                    title: "Keep awake with the lid closed",
                    detail: "Lid closed: screen may lock and sleep; Mac stays awake.",
                    label: "Keep awake with the lid closed",
                    isOn: Binding(get: { model.keepAwakeWithLidClosed }, set: { model.setKeepAwakeWithLidClosed($0) })
                )
                if model.lidHelperAvailable == false {
                    StaminaNotice(text: model.lidHelperMessage ?? "Lid helper is not running.")
                }
                StaminaToggleRow(
                    icon: "display",
                    title: "External display only",
                    detail: externalDisplay.detailText,
                    label: "External display only",
                    isOn: Binding(get: { externalDisplay.enabled }, set: { externalDisplay.setEnabled($0) })
                )
                if !externalDisplay.supported {
                    StaminaNotice(text: "External display only needs the private SkyLight display API, which is not available on this macOS.")
                }
                StaminaBulletRow(text: "External display only uses the private SkyLight display API. The lid stays open; the built-in display leaves the desktop while an external display is connected.")
                StaminaBulletRow(text: "Stamina blocks idle system sleep only. Display sleep, screen saver and lock screen follow macOS. Turn display sleep off for classic Caffeine behavior.")
                StaminaBulletRow(text: "Outside External display only, Stamina never forces the display off or on, and never locks the screen.")
            }

            SettingsGroup("Battery") {
                StaminaToggleRow(
                    icon: "battery.25",
                    title: "Stop keeping awake when the battery is low",
                    detail: "Only on battery, and not while charging.",
                    label: "Stop keeping awake when the battery is low",
                    isOn: Binding(get: { model.stopAtLowBattery }, set: { model.setStopAtLowBattery($0) })
                )
                if model.stopAtLowBattery {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text("Stop below")
                                .font(StaminaFonts.rowTitle)
                                .foregroundStyle(Color.staminaTextPrimary)
                            Spacer(minLength: 6)
                            Text("\(model.lowBatteryThreshold)%")
                                .font(StaminaFonts.number)
                                .monospacedDigit()
                                .foregroundStyle(Color.staminaAccentStrong)
                        }
                        StaminaSlider(
                            value: Binding(get: { Double(model.lowBatteryThreshold) }, set: { model.setLowBatteryThreshold(Int($0)) }),
                            range: 5...80,
                            step: 5
                        )
                        if let summary = batterySummary {
                            Text(summary)
                                .font(StaminaFonts.caption)
                                .foregroundStyle(Color.staminaTextSecondary)
                        }
                        Text("The low-battery guard only applies on battery power and while not charging.")
                            .font(StaminaFonts.caption)
                            .foregroundStyle(Color.staminaTextMuted)
                    }
                    .staminaCard(padding: 12, radius: 14)
                }
            }

            SettingsGroup("Good to know") {
                VStack(alignment: .leading, spacing: 8) {
                    StaminaBulletRow(text: "Quit or crash → IOPM assertions and the lid helper lease are released automatically.")
                    StaminaBulletRow(text: "With the lid helper running, closing the lid may lock and sleep the display, but keeps the Mac awake.")
                    StaminaBulletRow(text: "A session can be stopped with Stop, from the right-click menu, or with stamina://stop.")
                }
                .staminaCard(padding: 12, radius: 14)
            }
        }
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
        SettingsPageLayout(kicker: "Module", title: "Charging", subtitle: "Hold the battery in a healthy band while on AC.") {
            SettingsGroup("Limit") {
                StaminaToggleRow(
                    icon: "bolt.fill",
                    title: "Limit charging",
                    detail: "Core only: no discharge, calibration, health report or sailing.",
                    label: "Limit charging",
                    isOn: Binding(get: { model.enabled }, set: { model.setEnabled($0) })
                )
            }

            SettingsGroup("Current status") {
                ChargeStatusHero(model: model)
                if let message = model.helperMessage, !message.isEmpty {
                    if !model.helperReady {
                        StaminaNotice(text: message, actionTitle: "Install helper…", action: { shell.installHelper() })
                    } else {
                        StaminaNotice(text: message, tint: .staminaError)
                    }
                }
            }

            SettingsGroup("Charge window") {
                ChargeWindowCard(model: model)
                if model.alDenteRunning {
                    StaminaNotice(text: "AlDente is running — turn off its charge limit or quit it. Only one app should control charging.")
                }
                StaminaBulletRow(text: "Only applies on AC power. On battery the limit is inactive and charging is allowed.")
                StaminaBulletRow(text: "Quitting Stamina, a crash, or a helper restart restores normal charging.")
                StaminaBulletRow(text: "Firmware-managed mode can run from the battery above the upper limit (Apple behavior).")
            }

            SettingsGroup("Helper") {
                HelperCard(shell: shell)
            }
        }
    }
}

// MARK: - Fans

struct FanSettingsPage: View {
    @ObservedObject var shell: AppShell
    @ObservedObject var model: FanModule

    init(shell: AppShell) {
        self.shell = shell
        self.model = shell.fans
    }

    var body: some View {
        SettingsPageLayout(kicker: "Module", title: "Fans", subtitle: "Manual RPM, or let the system decide.") {
            SettingsGroup("Live telemetry") {
                FanTelemetryTiles(
                    fans: model.fans,
                    manual: model.mode == .manual,
                    emptyText: model.helperReady ? "Reading fans…" : "Fan data unavailable"
                )
                if let error = model.errorMessage, !error.isEmpty {
                    StaminaNotice(text: error, tint: .staminaError)
                }
            }

            SettingsGroup("Mode") {
                FanModeRow(model: model)
                StaminaBulletRow(text: "Auto hands control back to macOS. Manual applies one target RPM to all fans, clamped per fan to its own min/max.")
            }

            SettingsGroup("Manual target") {
                FanTargetCard(model: model)
            }

            SettingsGroup("Good to know") {
                VStack(alignment: .leading, spacing: 8) {
                    StaminaBulletRow(text: "Core only: live RPM + Auto/manual target RPM. No temperature charts, presets, curves or restore-on-launch.")
                    StaminaBulletRow(text: "Quit, crash, or helper restart returns the fans to system Auto.")
                }
                .staminaCard(padding: 12, radius: 14)
            }

            SettingsGroup("Helper") {
                HelperCard(shell: shell)
            }
        }
    }
}

// MARK: - About

struct AboutSettingsPage: View {
    var body: some View {
        SettingsPageLayout(kicker: "About", title: "Stamina", subtitle: "Three quiet modules. One small app.") {
            VStack(spacing: 10) {
                StaminaLogo(size: 96)
                Text("Stamina")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.staminaTextPrimary)
                Text("Version \(StaminaVersion.current)")
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextSecondary)
                Text("Keep your Mac going the long haul.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.staminaTextSecondary)
                    .multilineTextAlignment(.center)
                Text("MIT License · Open source")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.staminaTextSecondary)
                Text("No telemetry · No accounts")
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextMuted)
                HStack(spacing: 8) {
                    AboutLinkButton(icon: "chevron.left.forwardslash.chevron.right", title: "Repository", url: "https://github.com/greatyingzi/stamina")
                    AboutLinkButton(icon: "at", title: "X / Twitter", url: "https://x.com/greatYiTin")
                    AboutLinkButton(icon: "heart.fill", title: "Ko-fi", url: "https://ko-fi.com/yingzi62662")
                }
                .padding(.top, 2)
                HStack(spacing: 8) {
                    Text("551 KB zip").font(StaminaFonts.caption)
                    Text("·").foregroundStyle(Color.staminaTextMuted)
                    Text("1.1 MB app").font(StaminaFonts.caption)
                    Text("·").foregroundStyle(Color.staminaTextMuted)
                    Text("154 KB helper").font(StaminaFonts.caption)
                }
                .foregroundStyle(Color.staminaTextSecondary)
                Button("Quit Stamina") {
                    // Settings runs in the mirror UI process: NSApp.terminate here only
                    // closes the window. Tell the main process to quit so the charge
                    // lease is released.
                    UIBridge.send("quit")
                    NSApp.terminate(nil)
                }
                    .buttonStyle(StaminaSecondaryButtonStyle())
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity)
            .staminaCard(padding: 22, radius: 18)
        }
    }
}

private struct AboutLinkButton: View {
    let icon: String
    let title: String
    let url: String

    var body: some View {
        Button {
            if let url = URL(string: url) { NSWorkspace.shared.open(url) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.staminaAccentStrong)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.staminaTextPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.staminaRecessed)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.staminaBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(url)
    }
}

