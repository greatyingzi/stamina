import SwiftUI

struct StaminaIconTile: View {
    var icon: String
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(Color.staminaRecessed)
                .frame(width: size, height: size)
            Image(systemName: icon)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(Color.staminaAccentStrong)
        }
    }
}

struct StaminaSectionLabel: View {
    var title: String
    var trailing: String?

    var body: some View {
        HStack(spacing: 8) {
            Text(title.uppercased())
                .font(StaminaFonts.kicker)
                .tracking(0.9)
                .foregroundStyle(Color.staminaTextMuted)
            Spacer(minLength: 6)
            if let trailing = trailing {
                Text(trailing)
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}

struct StaminaToggleRow: View {
    var icon: String
    var title: String
    var detail: String
    var detailColor: Color = .staminaTextSecondary
    var label: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            StaminaIconTile(icon: icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(StaminaFonts.rowTitle)
                    .foregroundStyle(Color.staminaTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Text(detail)
                    .font(StaminaFonts.caption)
                    .foregroundStyle(detailColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 6)
            StaminaSwitch(isOn: $isOn, label: label)
        }
        .staminaRow()
        .staminaAnimation(StaminaMotion.state, value: isOn)
    }
}

struct StaminaInfoRow: View {
    var icon: String
    var title: String
    var value: String

    var body: some View {
        HStack(spacing: 10) {
            StaminaIconTile(icon: icon)
            Text(title)
                .font(StaminaFonts.rowTitle)
                .foregroundStyle(Color.staminaTextPrimary)
            Spacer(minLength: 6)
            Text(value)
                .font(StaminaFonts.caption)
                .foregroundStyle(Color.staminaTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .staminaRow()
    }
}

struct StaminaBulletRow: View {
    var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Color.staminaAccentStrong)
                .frame(width: 4, height: 4)
                .padding(.top, 5)
            Text(text)
                .font(StaminaFonts.caption)
                .foregroundStyle(Color.staminaTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct StaminaNotice: View {
    var text: String
    var icon: String = "exclamationmark.triangle.fill"
    var tint: Color = .staminaWarning
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(StaminaFonts.caption)
                .foregroundStyle(Color.staminaTextSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let actionTitle = actionTitle {
                Button(actionTitle) { action?() }
                    .buttonStyle(StaminaSecondaryButtonStyle())
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }
}

struct DurationChipRow: View {
    var selectedID: String?
    var onSelect: (String) -> Void
    @Namespace private var chipNamespace

    var body: some View {
        HStack(spacing: 6) {
            ForEach(DurationOption.presets) { option in
                let selected = selectedID == option.id
                Button(option.title) { onSelect(option.id) }
                    .buttonStyle(StaminaChipButtonStyle(selected: selected))
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                                .fill(Color.staminaAccent)
                                .matchedGeometryEffect(id: "awake.duration.pill", in: chipNamespace)
                        }
                    }
            }
        }
        .staminaAnimation(StaminaMotion.tab, value: selectedID)
    }
}

struct StaminaStepperButton: View {
    var icon: String
    var enabled: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(enabled ? Color.staminaAccentStrong : Color.staminaTextMuted.opacity(0.45))
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.staminaRecessed)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct ThresholdStepper: View {
    var title: String
    var value: Int
    var canDecrease: Bool
    var canIncrease: Bool
    var onDecrease: () -> Void
    var onIncrease: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Color.staminaTextMuted)
            HStack(spacing: 6) {
                StaminaStepperButton(icon: "minus", enabled: canDecrease, action: onDecrease)
                Spacer(minLength: 2)
                Text("\(value)%")
                    .font(StaminaFonts.number)
                    .monospacedDigit()
                    .foregroundStyle(Color.staminaTextPrimary)
                Spacer(minLength: 2)
                StaminaStepperButton(icon: "plus", enabled: canIncrease, action: onIncrease)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.staminaRecessed)
        )
    }
}

/// Horizontal 40-100% scale with a highlighted resume→stop band and a battery marker.
struct ChargeBandBar: View {
    var percent: Int?
    var resume: Int
    var stop: Int

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            // Zoom the scale around the configured band (e.g. 70–100 for 80/85), so a
            // narrow 5-point band is still readable. Clamp to the 40–100 percent domain.
            let low = max(40.0, min(70.0, Double(resume) - 10.0))
            let high = min(100.0, max(90.0, Double(stop) + 10.0))
            let span = max(1.0, high - low)
            let bandStart = CGFloat(max(0, min(1, (Double(resume) - low) / span))) * width
            let bandEnd = CGFloat(max(0, min(1, (Double(stop) - low) / span))) * width
            let bandWidth = max(2, bandEnd - bandStart)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.staminaTextPrimary.opacity(0.11))
                    .frame(width: width, height: 6)
                Capsule()
                    .fill(Color.staminaAccent.opacity(0.60))
                    .frame(width: bandWidth, height: 6)
                    .offset(x: bandStart)
                if let percent = percent {
                    let x = CGFloat(max(0, min(1, (Double(percent) - low) / span))) * width
                    Circle()
                        .fill(Color.staminaSurface)
                        .frame(width: 13, height: 13)
                        .overlay(Circle().strokeBorder(Color.staminaInk, lineWidth: 2))
                        .shadow(color: Color.staminaInk.opacity(0.18), radius: 2, x: 0, y: 1)
                        .offset(x: max(0, min(width - 13, x - 6.5)), y: -3.5)
                }
            }
            .frame(height: 22)
        }
        .frame(height: 22)
        .staminaAnimation(StaminaMotion.dial, value: percent)
        .staminaAnimation(StaminaMotion.dial, value: resume)
        .staminaAnimation(StaminaMotion.dial, value: stop)
    }
}

struct ChargeStatusHero: View {
    @ObservedObject var model: ChargeModule

    var body: some View {
        let holding = model.status == .holding || model.status == .discharging
        let percent = model.batteryPercent
        HStack(spacing: 12) {
            StaminaDial(
                progress: percent.map { Double($0) / 100.0 },
                size: 64,
                highlighted: holding,
                markers: [Double(model.resumePercent) / 100.0, Double(model.stopPercent) / 100.0]
            ) {
                VStack(spacing: 0) {
                    Text(percent.map { "\($0)" } ?? "—")
                        .font(StaminaFonts.value)
                        .monospacedDigit()
                        .foregroundStyle(holding ? Color.white : Color.staminaTextPrimary)
                    Text("%")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(holding ? Color.white.opacity(0.72) : Color.staminaTextSecondary)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(model.statusTitle)
                    .font(StaminaFonts.hero)
                    .foregroundStyle(holding ? Color.white : Color.staminaTextPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(model.statusDetail)
                    .font(StaminaFonts.caption)
                    .foregroundStyle(holding ? Color.white.opacity(0.78) : Color.staminaTextSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .staminaHero(holding)
        .staminaAnimation(StaminaMotion.state, value: holding)
    }
}

struct ChargeWindowCard: View {
    @ObservedObject var model: ChargeModule

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text("Charge window")
                    .font(StaminaFonts.rowTitle)
                    .foregroundStyle(Color.staminaTextPrimary)
                Spacer(minLength: 6)
                Text("\(model.resumePercent)–\(model.stopPercent)%")
                    .font(StaminaFonts.miniNumber)
                    .monospacedDigit()
                    .foregroundStyle(Color.staminaAccentStrong)
            }
            ChargeBandBar(percent: model.batteryPercent, resume: model.resumePercent, stop: model.stopPercent)
            HStack(spacing: 8) {
                ThresholdStepper(
                    title: "Stop at",
                    value: model.stopPercent,
                    canDecrease: model.stopPercent > 50,
                    canIncrease: model.stopPercent < 95,
                    onDecrease: { model.setStopPercent(model.stopPercent - 5) },
                    onIncrease: { model.setStopPercent(model.stopPercent + 5) }
                )
                ThresholdStepper(
                    title: "Resume",
                    value: model.resumePercent,
                    canDecrease: model.resumePercent > 40,
                    canIncrease: model.resumePercent < model.stopPercent - 5,
                    onDecrease: { model.setResumePercent(model.resumePercent - 5) },
                    onIncrease: { model.setResumePercent(model.resumePercent + 5) }
                )
            }
        }
        .staminaCard(padding: 11, radius: 15)
    }
}

struct FanTileView: View {
    let fan: FanInfo
    let manual: Bool

    private var fraction: Double {
        guard fan.max > 0 else { return 0 }
        return min(1, max(0, fan.current / fan.max))
    }

    var body: some View {
        VStack(spacing: 4) {
            StaminaDial(progress: fraction, size: 44) {
                StaminaFanBlades(rpm: fan.current, size: 16)
            }
            Text("\(Int(fan.current)) rpm")
                .font(StaminaFonts.number)
                .monospacedDigit()
                .foregroundStyle(Color.staminaTextPrimary)
            HStack(spacing: 4) {
                Text("Fan \(fan.index + 1)")
                    .font(StaminaFonts.caption.weight(.semibold))
                    .foregroundStyle(Color.staminaTextSecondary)
                Text("·")
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextMuted)
                Text(manual ? "Manual" : "Auto")
                    .font(StaminaFonts.caption.weight(.semibold))
                    .foregroundStyle(manual ? Color.staminaAccentStrong : Color.staminaTextSecondary)
            }
            Text("\(Int(fan.min))–\(Int(fan.max)) rpm")
                .font(StaminaFonts.caption)
                .foregroundStyle(Color.staminaTextMuted)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .staminaCard(padding: 9, radius: 14)
    }
}

/// A fan glyph whose rotation tracks the live RPM, mapped to a watchable speed
/// (1,200 rpm → 0.5 rev/s, 7,200 rpm → 3 rev/s; 0 rpm stops). Reduce Motion keeps it still.
struct StaminaFanBlades: View {
    let rpm: Double
    var size: CGFloat = 16
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0

    var body: some View {
        Image(systemName: "fan")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(Color.staminaTextPrimary)
            .rotationEffect(.degrees(angle))
            .task(id: rpm) {
                guard !reduceMotion else { return }
                if rpm <= 20 {
                    angle = 0
                    return
                }
                let revsPerSecond = min(3.2, max(0.15, rpm / 2400.0))
                let step = 360.0 * revsPerSecond / 60.0
                while !Task.isCancelled {
                    angle += step
                    try? await Task.sleep(nanoseconds: 16_666_666)
                }
            }
    }
}

struct FanTelemetryTiles: View {
    let fans: [FanInfo]
    let manual: Bool
    let emptyText: String

    var body: some View {
        if fans.isEmpty {
            HStack(spacing: 8) {
                StaminaIconTile(icon: "fan")
                Text(emptyText)
                    .font(StaminaFonts.small)
                    .foregroundStyle(Color.staminaTextSecondary)
                Spacer()
            }
            .staminaCard(padding: 11, radius: 14)
        } else {
            HStack(spacing: 8) {
                ForEach(fans) { fan in
                    FanTileView(fan: fan, manual: manual || fan.forced)
                }
            }
        }
    }
}

struct FanModeRow: View {
    @ObservedObject var model: FanModule
    @Namespace private var modeNamespace

    var body: some View {
        HStack(spacing: 8) {
            modeButton(
                icon: "arrow.uturn.backward.circle",
                title: "Auto",
                selected: model.mode == .auto,
                enabled: model.helperReady,
                action: { model.applyAuto() }
            )
            modeButton(
                icon: "slider.horizontal.3",
                title: "Manual",
                selected: model.mode == .manual,
                enabled: model.helperReady && !model.fans.isEmpty,
                action: { model.applyManualTarget() }
            )
        }
        .staminaAnimation(StaminaMotion.tab, value: model.mode)
    }

    private func modeButton(
        icon: String,
        title: String,
        selected: Bool,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .foregroundStyle(selected ? Color.staminaAccent : Color.staminaTextSecondary)
                Text(title)
            }
        }
        .buttonStyle(StaminaModeButtonStyle(selected: selected))
        .disabled(!enabled)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                    .fill(Color.staminaInk)
                    .overlay(
                        RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                            .strokeBorder(Color.staminaAccent.opacity(0.22), lineWidth: 1)
                    )
                    .matchedGeometryEffect(id: "fan.mode.pill", in: modeNamespace)
            }
        }
    }
}

struct FanTargetCard: View {
    @ObservedObject var model: FanModule

    private var range: ClosedRange<Double> {
        if model.fans.isEmpty { return 1200...6000 }
        let lo = model.minAllRPM
        let hi = max(lo + 100, model.maxAllRPM)
        return lo...hi
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Manual target")
                    .font(StaminaFonts.rowTitle)
                    .foregroundStyle(Color.staminaTextPrimary)
                Spacer(minLength: 6)
                Text("\(model.targetRPM) rpm")
                    .font(StaminaFonts.miniNumber)
                    .monospacedDigit()
                    .foregroundStyle(Color.staminaAccentStrong)
            }
            StaminaSlider(
                value: Binding(
                    get: { Double(model.targetRPM) },
                    set: { model.setTargetRPM(Int($0.rounded())) }
                ),
                range: range,
                step: 50
            )
            .disabled(!model.helperReady || model.fans.isEmpty)
            HStack(spacing: 8) {
                Text(model.rangeText)
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text("applies live")
                    .font(StaminaFonts.caption)
                    .foregroundStyle(Color.staminaTextMuted)
            }
        }
        .staminaCard(padding: 11, radius: 14)
    }
}
