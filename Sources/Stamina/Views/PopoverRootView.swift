import SwiftUI

/// Unified popover: header + module switcher + current module + footer.
struct PopoverRootView: View {
    @ObservedObject var shell: AppShell
    var onOpenSettings: () -> Void
    var onInstallHelper: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            moduleSwitcher
            moduleContent
            footer
        }
        .padding(16)
        .frame(width: 336, height: 440)
        .background(StaminaBackground())
    }

    private var header: some View {
        HStack(spacing: 10) {
            StaminaLogo(size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text("Stamina")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Keep your Mac going.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(StaminaIconButtonStyle())
            .help("Settings")
        }
    }

    private var moduleSwitcher: some View {
        HStack(spacing: 6) {
            ForEach(shell.modules) { module in
                Button {
                    shell.selectedModule = module
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: module.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(module.title)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(shell.selectedModule == module ? Color.white : Color.primary.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(shell.selectedModule == module ? Color.staminaAccentStrong : Color.primary.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var moduleContent: some View {
        switch shell.selectedModule {
        case .awake:
            AwakePanelView(model: shell.awake)
        case .charging:
            ChargePanelView(model: shell.charge, onInstallHelper: onInstallHelper)
        case .fans:
            FanPanelView(model: shell.fans, onInstallHelper: onInstallHelper)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(helperFooterText)
                .font(.system(size: 10.5))
                .foregroundStyle(shell.helperNeedsUpdate ? Color.orange : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Button("Quit") { onQuit() }
                .buttonStyle(.plain)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 2)
    }

    private var helperFooterText: String {
        if shell.helperNeedsUpdate { return "Helper needs update — install/update the helper." }
        if let version = shell.helperVersion { return "Helper v\(version) · running" }
        return "Helper not installed."
    }
}

struct StaminaIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.secondary)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : 0.06))
            )
    }
}
