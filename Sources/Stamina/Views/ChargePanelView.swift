import SwiftUI

/// Charging module panel: core only (limit toggle + 85/80 band + status).
struct ChargePanelView: View {
    @ObservedObject var model: ChargeModule
    var onInstallHelper: () -> Void

    private var highlighted: Bool { model.status == .holding }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            statusCard
            limitRow
            thresholdRow(title: "Stop charging at", value: model.stopPercent, canDecrease: model.stopPercent > 50, canIncrease: model.stopPercent < 95) {
                model.setStopPercent(model.stopPercent - 5)
            } onIncrease: {
                model.setStopPercent(model.stopPercent + 5)
            }
            thresholdRow(title: "Resume charging below", value: model.resumePercent, canDecrease: model.resumePercent > 40, canIncrease: model.resumePercent < model.stopPercent - 5) {
                model.setResumePercent(model.resumePercent - 5)
            } onIncrease: {
                model.setResumePercent(model.resumePercent + 5)
            }
            if model.alDenteRunning {
                warningRow("AlDente is running — turn off its charge limit or quit it. Only one app should write CH0B.")
            }
            if !model.helperReady {
                helperRow
            }
            if let message = model.helperMessage, !model.helperReady {
                Text(message)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
        }
    }

    private var statusColor: Color {
        switch model.status {
        case .holding: return Color.staminaActiveTop
        case .charging: return Color.staminaCaramel
        case .inactiveBattery: return Color.secondary
        case .needsHelper, .unsupported: return Color.orange
        case .error: return Color.orange
        default: return Color.secondary
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(model.status == .holding ? Color.white.opacity(0.18) : Color.primary.opacity(0.06))
                        .frame(width: 44, height: 44)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(model.status == .holding ? Color.white : statusColor)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.batteryPercent.map { "Battery \($0)%" } ?? "Battery —")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(model.status == .holding ? Color.white : Color.primary)
                    Text(model.statusTitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(model.status == .holding ? Color.white.opacity(0.92) : .secondary)
                }
                Spacer(minLength: 4)
            }
            Text(model.statusDetail)
                .font(.system(size: 11))
                .foregroundStyle(model.status == .holding ? Color.white.opacity(0.85) : .secondary)
                .lineLimit(2)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    model.status == .holding
                        ? AnyShapeStyle(LinearGradient(colors: [Color.staminaActiveTop, Color.staminaActiveBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.primary.opacity(0.06))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(model.status == .holding ? Color.white.opacity(0.16) : Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var limitRow: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.staminaCaramel.opacity(0.14))
                    .frame(width: 30, height: 30)
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.staminaCaramel)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Limit charging")
                    .font(.system(size: 13, weight: .medium))
                Text(model.enabled ? "Keep the battery in a healthy band." : "Charging normally.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            StaminaSwitch(
                isOn: Binding(get: { model.enabled }, set: { model.setEnabled($0) }),
                label: "Limit charging"
            )
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.primary.opacity(0.04)))
    }

    private func thresholdRow(title: String, value: Int, canDecrease: Bool, canIncrease: Bool, onDecrease: @escaping () -> Void, onIncrease: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
            Spacer(minLength: 4)
            Button(action: onDecrease) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(canDecrease ? Color.staminaAccentStrong : Color.secondary.opacity(0.4))
            }
            .buttonStyle(.plain)
            .disabled(!canDecrease)
            Text("\(value)%")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(minWidth: 42)
            Button(action: onIncrease) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(canIncrease ? Color.staminaAccentStrong : Color.secondary.opacity(0.4))
            }
            .buttonStyle(.plain)
            .disabled(!canIncrease)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.035)))
    }

    private func warningRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.orange)
            Text(text)
                .font(.system(size: 10.5))
                .foregroundStyle(.orange)
                .lineLimit(2)
        }
        .padding(.horizontal, 4)
    }

    private var helperRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.orange)
            Text("Helper update needed")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Button("Install helper…") { onInstallHelper() }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .font(.system(size: 11))
        }
        .padding(.horizontal, 4)
    }
}
