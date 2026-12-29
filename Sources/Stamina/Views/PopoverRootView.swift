import SwiftUI

/// Unified popover: fixed header, fixed module rail, top-aligned module lane, bottom-anchored footer.
struct PopoverRootView: View {
    @ObservedObject var shell: AppShell
    var onOpenSettings: () -> Void
    var onInstallHelper: () -> Void
    var onQuit: () -> Void
    @Namespace private var moduleNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(height: 38)
            moduleSwitcher
                .padding(.top, 10)
            ZStack(alignment: .topLeading) {
                moduleContent
                    .id(shell.selectedModule)
                    .transition(
                        reduceMotion ? .opacity :
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: 8)),
                            removal: .opacity.combined(with: .offset(y: -4))
                        )
                    )
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .staminaAnimation(StaminaMotion.page, value: shell.selectedModule)
            footer
                .padding(.top, 10)
        }
        .padding(16)
        .frame(width: StaminaLayout.popoverWidth, height: StaminaLayout.popoverHeight)
        .background(StaminaBackground())
        .clipShape(RoundedRectangle(cornerRadius: StaminaLayout.popoverRadius, style: .continuous))
    }

    private var header: some View {
        HStack(spacing: 10) {
            StaminaLogo(size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text("Stamina")
                    .font(StaminaFonts.brand)
                    .foregroundStyle(Color.staminaTextPrimary)
                Text("Keep your Mac going.")
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(StaminaIconButtonStyle())
            .help("Settings")
        }
    }

    private var moduleSwitcher: some View {
        HStack(spacing: 6) {
            ForEach(shell.modules) { module in
                let selected = shell.selectedModule == module
                Button {
                    shell.selectedModule = module
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: module.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(selected ? Color.staminaAccent : Color.staminaTextMuted)
                        Text(module.title)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Color.white : Color.staminaTextSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                            .fill(Color.staminaInk)
                            .overlay(
                                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                                    .strokeBorder(Color.staminaAccent.opacity(0.22), lineWidth: 1)
                            )
                            .matchedGeometryEffect(id: "popover.module.pill", in: moduleNamespace)
                    }
                }
            }
        }
        .frame(height: 34)
        .staminaAnimation(StaminaMotion.tab, value: shell.selectedModule)
    }

    @ViewBuilder
    private var moduleContent: some View {
        switch shell.selectedModule {
        case .awake:
            AwakePanelView(model: shell.awake)
        case .charging:
            ChargePanelView(model: shell.charge, onInstallHelper: onInstallHelper, helperNeedsUpdate: shell.helperNeedsUpdate)
        case .fans:
            FanPanelView(model: shell.fans, onInstallHelper: onInstallHelper, helperNeedsUpdate: shell.helperNeedsUpdate)
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(footerDotColor)
                .frame(width: 6, height: 6)
            Text(helperFooterText)
                .font(StaminaFonts.caption)
                .foregroundStyle(shell.helperNeedsUpdate ? Color.staminaWarning : Color.staminaTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if shell.helperNeedsUpdate {
                Button("Install helper") { onInstallHelper() }
                    .buttonStyle(StaminaGhostButtonStyle())
                    .font(StaminaFonts.small)
                    .fixedSize()
            }
            Button("Quit") { onQuit() }
                .buttonStyle(StaminaGhostButtonStyle())
                .font(StaminaFonts.small)
                .fixedSize()
        }
        .frame(height: 18)
    }

    private var footerDotColor: Color {
        if shell.helperNeedsUpdate { return .staminaWarning }
        if shell.helperVersion != nil { return .staminaAccentStrong }
        return .staminaTextMuted
    }

    private var helperFooterText: String {
        if shell.helperNeedsUpdate {
            return shell.helperVersion == nil ? "Helper not installed" : "Helper update needed"
        }
        if let version = shell.helperVersion { return "Helper v\(version) · running" }
        return "Helper not installed"
    }
}
