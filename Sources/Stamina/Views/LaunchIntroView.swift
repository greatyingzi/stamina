import SwiftUI

/// Launch intro: the S ribbon draws in, the wordmark settles, and the three modules
/// arrive one after another. Deterministic timeline (seconds) so it can also be
/// rendered frame-by-frame in previews. Ends by fading out and terminating the helper.
struct LaunchIntroView: View {
    var fixedTime: Double? = nil
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: Date?
    @State private var scheduledFinish = false

    private static let moduleBeats: [(icon: String, title: String)] = [
        ("sun.max.fill", "Awake"),
        ("battery.75", "Charging"),
        ("fan", "Fans")
    ]

    var body: some View {
        TimelineView(.animation) { context in
            let since = startedAt ?? Date.distantFuture
            let elapsed = fixedTime ?? (reduceMotion ? 1.0 : max(0, context.date.timeIntervalSince(since)))
            content(at: elapsed)
        }
        .frame(width: StaminaLayout.introWidth, height: StaminaLayout.introHeight)
        .background(StaminaBackground())
        .clipShape(RoundedRectangle(cornerRadius: StaminaLayout.popoverRadius, style: .continuous))
        .accessibilityHidden(true)
        .onAppear {
            guard fixedTime == nil, !scheduledFinish else { return }
            scheduledFinish = true
            startedAt = Date()
            let hold = reduceMotion ? StaminaMotion.introReduceHold : StaminaMotion.introEnd
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { onFinish() }
        }
    }

    private func content(at t: Double) -> some View {
        let card = introEaseOut(introClamp(t / 0.20))
        let ribbon = introEaseOut(introClamp((t - 0.02) / 0.44))
        let logo = introEaseOut(introClamp((t - 0.02) / 0.40))
        let title = introEaseOut(introClamp((t - 0.24) / 0.24))
        let tagline = introEaseOut(introClamp((t - 0.34) / 0.24))
        let glow = introEaseOut(introClamp((t - 0.06) / 0.42))
        let exit = introEaseIn(introClamp((t - StaminaMotion.introFadeOutStart) / StaminaMotion.introFadeDuration))

        return ZStack {
            RadialGradient(
                colors: [Color.staminaAccent.opacity(0.34 * (1 - exit)), Color.staminaAccent.opacity(0.0)],
                center: .center,
                startRadius: 6,
                endRadius: 96
            )
            .frame(width: 220, height: 220)
            .scaleEffect(0.64 + 0.36 * glow)
            .opacity(glow * (1 - exit))
            .offset(y: -48)

            VStack(spacing: 9) {
                StaminaLogo(size: 70, withShadow: true, ribbonTrim: ribbon)
                    .scaleEffect(0.80 + 0.20 * logo)
                    .opacity(logo)

                VStack(spacing: 2) {
                    Text("Stamina")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.staminaTextPrimary)
                        .opacity(title)
                        .offset(y: (1 - title) * 8)
                    Text("Keep your Mac going.")
                        .font(StaminaFonts.small)
                        .foregroundStyle(Color.staminaTextSecondary)
                        .opacity(tagline)
                        .offset(y: (1 - tagline) * 8)
                }

                HStack(spacing: 6) {
                    ForEach(Array(Self.moduleBeats.enumerated()), id: \.offset) { index, beat in
                        let appear = introEaseOut(introClamp((t - (0.52 + Double(index) * 0.08)) / 0.22))
                        IntroModulePill(icon: beat.icon, title: beat.title)
                            .opacity(appear)
                            .offset(y: (1 - appear) * 7)
                            .scaleEffect(0.92 + 0.08 * appear)
                    }
                }
                .padding(.top, 4)
            }
            .padding(.vertical, 14)
            .opacity(card * (1 - exit))
            .scaleEffect((0.96 + 0.04 * card) * (1 - 0.03 * exit))
            .offset(y: (1 - card) * 8)
        }
    }
}

private struct IntroModulePill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Color.staminaAccentStrong)
            Text(title)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.staminaTextSecondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.staminaSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.staminaBorder, lineWidth: 1)
        )
    }
}

private func introClamp(_ x: Double) -> Double { min(1, max(0, x)) }
private func introEaseOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
private func introEaseIn(_ x: Double) -> Double { x * x * x }
