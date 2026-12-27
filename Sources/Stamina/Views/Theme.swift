import SwiftUI
import AppKit

extension Color {
    static let staminaCaramel = Color(red: 192.0 / 255.0, green: 107.0 / 255.0, blue: 50.0 / 255.0)       // #C06B32
    static let staminaAccentStrong = Color(red: 154.0 / 255.0, green: 79.0 / 255.0, blue: 39.0 / 255.0)  // #9A4F27
    static let staminaEspresso = Color(red: 59.0 / 255.0, green: 36.0 / 255.0, blue: 23.0 / 255.0)       // #3B2417
    static let staminaCream = Color(red: 250.0 / 255.0, green: 240.0 / 255.0, blue: 222.0 / 255.0)       // #FAF0DE
    static let staminaActiveTop = Color(red: 176.0 / 255.0, green: 90.0 / 255.0, blue: 40.0 / 255.0)     // #B05A28
    static let staminaActiveBottom = Color(red: 99.0 / 255.0, green: 51.0 / 255.0, blue: 27.0 / 255.0)   // #63331B
}

/// The little rounded-square mark used in the popover, Settings and About screens.
struct StaminaLogo: View {
    var size: CGFloat = 38

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color.staminaActiveTop, Color.staminaActiveBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(Color.staminaCream)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: max(1, size * 0.02))
            )
            .frame(width: size, height: size)
            .shadow(color: Color.staminaEspresso.opacity(0.18), radius: size * 0.08, y: size * 0.04)
    }
}

struct StaminaBackground: View {
    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            LinearGradient(
                colors: [Color.staminaCaramel.opacity(0.16), Color.staminaCaramel.opacity(0.0)],
                startPoint: .topLeading,
                endPoint: .center
            )
        }
    }
}

/// A small renderer-friendly slider drawn in SwiftUI (used by the Fans module).
struct StaminaSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let span = max(0.001, range.upperBound - range.lowerBound)
            let fraction = CGFloat(min(1, max(0, (value - range.lowerBound) / span)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12)).frame(height: 4)
                Capsule().fill(Color.staminaCaramel).frame(width: width * fraction, height: 4)
                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .shadow(color: Color.black.opacity(0.2), radius: 2, x: 0, y: 1)
                    .overlay(Circle().strokeBorder(Color.staminaCaramel.opacity(0.4), lineWidth: 1))
                    .offset(x: max(0, min(width - 16, width * fraction - 8)))
            }
            .frame(height: 20)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
                let usable = max(1, width - 16)
                let f = min(1, max(0, (gesture.location.x - 8) / usable))
                let raw = range.lowerBound + Double(f) * span
                let stepped = (raw / step).rounded() * step
                value = min(range.upperBound, max(range.lowerBound, stepped))
            })
        }
        .frame(height: 20)
    }
}

/// A small, renderer-friendly switch drawn entirely in SwiftUI.
struct StaminaSwitch: View {
    @Binding var isOn: Bool
    var label: String
    var tint: Color = .staminaCaramel

    var body: some View {
        Button(action: { $isOn.wrappedValue.toggle() }) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isOn ? tint : Color.primary.opacity(0.18))
                    .frame(width: 31, height: 19)
                Circle()
                    .fill(Color.white)
                    .frame(width: 15, height: 15)
                    .shadow(color: Color.black.opacity(0.2), radius: 1, x: 0, y: 1)
                    .offset(x: isOn ? 14 : 2)
                    .animation(.easeInOut(duration: 0.15), value: isOn)
            }
            .frame(width: 31, height: 19)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .help(isOn ? "On" : "Off")
    }
}

struct StaminaChipButtonStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.85))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.staminaAccentStrong : Color.primary.opacity(0.07))
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
