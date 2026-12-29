import SwiftUI

/// Awake module's core panel (rendered inside PopoverRootView).
struct AwakePanelView: View {
    @ObservedObject var model: AwakeModule

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    private var statusSubtitle: String {
        if !model.isActive { return "Display can sleep." }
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

    private var dialProgress: Double? {
        guard model.isActive else { return nil }
        if let endDate = model.endDate {
            let total = DurationOption.option(for: model.activeDurationID ?? model.defaultDurationID).seconds
            if let total = total, total > 0 {
                return min(1, max(0, endDate.timeIntervalSinceNow / Double(total)))
            }
        }
        return 1.0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            statusHero
            durationSection
            displaySleepRow
            lidAwakeRow
        }
    }

    private var statusHero: some View {
        let active = model.isActive
        return HStack(spacing: 12) {
            StaminaDial(progress: dialProgress, size: 56, highlighted: active) {
                Image(systemName: active ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Color.staminaTextPrimary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(active ? "Mac is awake" : "Normal sleep")
                    .font(StaminaFonts.hero)
                    .foregroundStyle(active ? Color.white : Color.staminaTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(statusSubtitle)
                    .font(StaminaFonts.small)
                    .foregroundStyle(active ? Color.white.opacity(0.80) : Color.staminaTextSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Button(active ? "Stop" : "Start") {
                if active { model.stop() } else { model.start() }
            }
            .buttonStyle(StaminaStatusButtonStyle(active: active))
        }
        .staminaHero(active)
        .staminaAnimation(StaminaMotion.state, value: active)
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            StaminaSectionLabel(title: "Duration", trailing: model.isActive ? durationHint : nil)
            DurationChipRow(selectedID: model.isActive ? model.activeDurationID : nil) { id in
                model.start(durationID: id)
            }
        }
    }

    private var displaySleepRow: some View {
        StaminaToggleRow(
            icon: "moon.fill",
            title: "Let the display sleep",
            detail: model.allowDisplaySleep ? "Screen may dim, lock and sleep." : "Screen stays on — Caffeine mode.",
            label: "Let the display sleep",
            isOn: Binding(
                get: { model.allowDisplaySleep },
                set: { model.setAllowDisplaySleep($0) }
            )
        )
    }

    private var lidSubtitle: String {
        if !model.keepAwakeWithLidClosed { return "Lid close sleeps the Mac." }
        if model.lidHelperAvailable == false { return model.lidHelperMessage ?? "Lid helper is not running." }
        return "Lid closed: Mac stays awake."
    }

    private var lidSubtitleColor: Color {
        if model.keepAwakeWithLidClosed && model.lidHelperAvailable == false { return .staminaWarning }
        return .staminaTextSecondary
    }

    private var lidAwakeRow: some View {
        StaminaToggleRow(
            icon: "laptopcomputer",
            title: "Keep awake with lid closed",
            detail: lidSubtitle,
            detailColor: lidSubtitleColor,
            label: "Keep awake with lid closed",
            isOn: Binding(
                get: { model.keepAwakeWithLidClosed },
                set: { model.setKeepAwakeWithLidClosed($0) }
            )
        )
    }
}
