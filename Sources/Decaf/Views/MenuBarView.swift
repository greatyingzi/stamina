import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel

    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            statusCard
            durationSection
            displaySleepRow
            lidAwakeRow
            footer
        }
        .padding(18)
        .frame(width: 336, height: 444)
        .background(DecafBackground())
    }

    private var header: some View {
        HStack(spacing: 11) {
            DecafLogo(size: 40)
            VStack(alignment: .leading, spacing: 1) {
                Text("Decaf")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Screen off is fine. Sleep is not.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(IconButtonStyle())
            .help("Settings")
        }
    }

    private var statusSubtitle: String {
        if !model.isActive {
            return "Display can sleep."
        }
        if model.endDate != nil {
            let left = DurationOption.formatCountdown(model.remainingSeconds ?? 0)
            return "\(left) left"
        }
        return "Until you stop it"
    }

    private var durationHint: String {
        if let endDate = model.endDate {
            return "ends \(Self.timeFormatter.string(from: endDate)) · tap to restart"
        }
        return "tap to restart"
    }

    private var statusCard: some View {
        let active = model.isActive
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(active ? Color.white.opacity(0.18) : Color.primary.opacity(0.06))
                    .frame(width: 44, height: 44)
                Image(systemName: active ? "cup.and.saucer.fill" : "moon.zzz.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(active ? "Mac is awake" : "Normal sleep")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Color.primary)
                Text(statusSubtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(active ? Color.white.opacity(0.92) : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Button(active ? "Stop" : "Start") {
                if active { model.stop() } else { model.start() }
            }
            .buttonStyle(StatusCardButtonStyle(active: active))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    active
                        ? AnyShapeStyle(LinearGradient(colors: [Color.decafActiveTop, Color.decafActiveBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.primary.opacity(0.06))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(active ? Color.white.opacity(0.16) : Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("KEEP AWAKE FOR")
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Spacer()
                if model.isActive {
                    Text(durationHint)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            HStack(spacing: 6) {
                ForEach(DurationOption.presets) { option in
                    Button(option.title) {
                        model.start(durationID: option.id)
                    }
                    .buttonStyle(DecafChipButtonStyle(selected: model.isActive && model.activeDurationID == option.id))
                }
            }
        }
    }

    private var displaySleepRow: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.decafCaramel.opacity(0.14))
                    .frame(width: 30, height: 30)
                Image(systemName: "moon.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.decafCaramel)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Let the display sleep")
                    .font(.system(size: 13, weight: .medium))
                Text(model.allowDisplaySleep ? "Screen may dim, lock and sleep." : "Screen stays on — Caffeine mode.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            DecafSwitch(
                isOn: Binding(
                    get: { model.allowDisplaySleep },
                    set: { model.setAllowDisplaySleep($0) }
                ),
                label: "Let the display sleep"
            )
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var lidSubtitle: String {
        if !model.keepAwakeWithLidClosed {
            return "Lid close sleeps the Mac."
        }
        if model.lidHelperAvailable == false {
            return model.lidHelperMessage ?? "Lid helper is not running."
        }
        return "Lid closed: Mac stays awake."
    }

    private var lidSubtitleColor: Color {
        if model.keepAwakeWithLidClosed && model.lidHelperAvailable == false {
            return .orange
        }
        return .secondary
    }

    private var lidAwakeRow: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.decafCaramel.opacity(0.14))
                    .frame(width: 30, height: 30)
                Image(systemName: "laptopcomputer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.decafCaramel)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Keep awake with lid closed")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Text(lidSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(lidSubtitleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            DecafSwitch(
                isOn: Binding(
                    get: { model.keepAwakeWithLidClosed },
                    set: { model.setKeepAwakeWithLidClosed($0) }
                ),
                label: "Keep awake with lid closed"
            )
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text("Screen & lock follow macOS.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Quit") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
        }
        .padding(.top, 2)
    }
}

private struct IconButtonStyle: ButtonStyle {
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

private struct StatusCardButtonStyle: ButtonStyle {
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(active ? Color.decafEspresso : Color.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(active ? Color.white.opacity(0.92) : Color.decafAccentStrong)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}
