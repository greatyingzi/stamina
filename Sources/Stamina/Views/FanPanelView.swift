import SwiftUI

/// Fans module panel: core only (live RPM/mode, Auto, manual target RPM).
struct FanPanelView: View {
    @ObservedObject var model: FanModule
    var onInstallHelper: () -> Void

    private var sliderRange: ClosedRange<Double> {
        if model.fans.isEmpty { return 1200...6000 }
        let lo = model.minAllRPM
        let hi = max(lo + 100, model.maxAllRPM)
        return lo...hi
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            fanList
            modeRow
            targetSection
            if model.helperReady == false {
                helperRow
            }
            if let error = model.errorMessage {
                Text(error)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var fanList: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.fans.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "fan")
                        .foregroundStyle(.secondary)
                    Text(model.helperReady ? "Reading fans…" : "Fan data unavailable")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            } else {
                ForEach(model.fans) { fan in
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.staminaCaramel.opacity(0.14))
                                .frame(width: 30, height: 30)
                            Image(systemName: "fan")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.staminaCaramel)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Fan \(fan.index + 1)")
                                .font(.system(size: 13, weight: .medium))
                            Text("\(Int(fan.current)) rpm · \((model.mode == .manual || fan.forced) ? "Manual" : "Auto")")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text("\(Int(fan.min))–\(Int(fan.max)) rpm")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.04)))
                }
            }
        }
    }

    private var modeRow: some View {
        HStack(spacing: 6) {
            modeButton(title: "Auto", symbol: "arrow.uturn.backward.circle", selected: model.mode == .auto, action: { model.applyAuto() })
            modeButton(title: "Manual", symbol: "slider.horizontal.3", selected: model.mode == .manual, action: { model.applyManualTarget() })
        }
    }

    private func modeButton(title: String, symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(.system(size: 12, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.8))
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? Color.staminaAccentStrong : Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .disabled(!model.helperReady || model.busy)
    }

    private var targetSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Manual target RPM")
                    .font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text("\(model.targetRPM) rpm")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.staminaAccentStrong)
            }
            StaminaSlider(
                value: Binding(
                    get: { Double(model.targetRPM) },
                    set: { model.setTargetRPM(Int($0.rounded())) }
                ),
                range: sliderRange,
                step: 50
            )
            .disabled(!model.helperReady || model.fans.isEmpty || model.busy)

            HStack(spacing: 8) {
                Text(model.rangeText)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(model.busy ? "Setting…" : "Set RPM") {
                    model.applyManualTarget()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.staminaAccentStrong)
                .controlSize(.small)
                .font(.system(size: 11.5, weight: .semibold))
                .disabled(!model.helperReady || model.fans.isEmpty || model.busy)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.primary.opacity(0.04)))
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
