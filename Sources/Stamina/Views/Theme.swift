import SwiftUI
import AppKit

// MARK: - Palette (Volt & Ink)

private func staminaNSColor(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    return NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
        green: CGFloat((hex >> 8) & 0xff) / 255.0,
        blue: CGFloat(hex & 0xff) / 255.0,
        alpha: alpha
    )
}

private func staminaDynamicColor(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
    return Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return staminaNSColor(dark, alpha: alpha)
        }
        return staminaNSColor(light, alpha: alpha)
    }))
}

extension Color {
    static let staminaCanvas = staminaDynamicColor(light: 0xF4F6F4, dark: 0x0D1210)
    static let staminaSurface = staminaDynamicColor(light: 0xFFFFFF, dark: 0x161E1A)
    static let staminaRecessed = staminaDynamicColor(light: 0xEEF2EE, dark: 0x1B2420)
    static let staminaBorder = staminaDynamicColor(light: 0xE2E9E3, dark: 0x26342C)
    static let staminaTextPrimary = staminaDynamicColor(light: 0x111A16, dark: 0xEEF4EF)
    static let staminaTextSecondary = staminaDynamicColor(light: 0x4F6258, dark: 0xA6B8AD)
    static let staminaTextMuted = staminaDynamicColor(light: 0x596B61, dark: 0x83968C)

    static let staminaInk = Color(red: 14.0 / 255.0, green: 26.0 / 255.0, blue: 21.0 / 255.0)             // #0E1A15
    static let staminaHeroTop = staminaDynamicColor(light: 0x174B37, dark: 0x123F30)
    static let staminaHeroBottom = Color(red: 7.0 / 255.0, green: 23.0 / 255.0, blue: 19.0 / 255.0)       // #071713
    static let staminaAccent = Color(red: 183.0 / 255.0, green: 242.0 / 255.0, blue: 107.0 / 255.0)     // #B7F26B
    static let staminaAccentStrong = staminaDynamicColor(light: 0x337C28, dark: 0x9EE35C)
    static let staminaWarning = staminaDynamicColor(light: 0x9A5A1C, dark: 0xF3A64B)
    static let staminaError = staminaDynamicColor(light: 0xB44A36, dark: 0xFF7A66)
}

enum StaminaFonts {
    static let brand = Font.system(size: 20, weight: .bold, design: .rounded)
    static let pageTitle = Font.system(size: 21, weight: .bold, design: .rounded)
    static let hero = Font.system(size: 16.5, weight: .bold, design: .rounded)
    static let value = Font.system(size: 17, weight: .bold, design: .rounded)
    static let rowTitle = Font.system(size: 13, weight: .semibold)
    static let body = Font.system(size: 12.5, weight: .regular)
    static let small = Font.system(size: 11.5, weight: .regular)
    static let caption = Font.system(size: 10.5, weight: .regular)
    static let kicker = Font.system(size: 10, weight: .bold)
    static let number = Font.system(size: 13, weight: .semibold, design: .rounded)
    static let miniNumber = Font.system(size: 11.5, weight: .semibold, design: .rounded)
}

enum StaminaLayout {
    static let popoverWidth: CGFloat = 336
    static let popoverHeight: CGFloat = 456
    static let settingsWidth: CGFloat = 720
    static let settingsHeight: CGFloat = 560
    static let sidebarWidth: CGFloat = 188
    static let pageHorizontalInset: CGFloat = 28
    static let pageTopInset: CGFloat = 24
    static let pageBottomInset: CGFloat = 20
    static let cardRadius: CGFloat = 16
    static let rowRadius: CGFloat = 13
    static let chipRadius: CGFloat = 9
    static let popoverRadius: CGFloat = 16
    static let introWidth: CGFloat = 336
    static let introHeight: CGFloat = 210
}

enum StaminaMotion {
    static let press = Animation.easeOut(duration: 0.10)
    static let tab = Animation.easeInOut(duration: 0.22)
    static let state = Animation.easeInOut(duration: 0.24)
    static let page = Animation.spring(response: 0.36, dampingFraction: 0.86)
    static let dial = Animation.easeInOut(duration: 0.32)
    static let toggle = Animation.spring(response: 0.28, dampingFraction: 0.82)
    static let enter = Animation.spring(response: 0.42, dampingFraction: 0.86)
    static let exit = Animation.easeIn(duration: 0.18)
    static let introFadeOutStart = 1.20
    static let introFadeDuration = 0.18
    static let introEnd = 1.42
    static let introReduceHold = 0.9
}

struct StaminaAnimationModifier<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

extension View {
    func staminaAnimation<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(StaminaAnimationModifier(animation: animation, value: value))
    }
}

/// First-frame entrance for popover / settings windows. Scales from the anchored edge and
/// settles; reduced-motion users get the content immediately.
struct StaminaEntrance<Content: View>: View {
    var anchor: UnitPoint = .top
    var drop: CGFloat = -6
    var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    init(anchor: UnitPoint = .top, drop: CGFloat = -6, @ViewBuilder content: () -> Content) {
        self.anchor = anchor
        self.drop = drop
        self.content = content()
    }

    var body: some View {
        content
            .opacity(landed ? 1 : 0)
            .scaleEffect(landed ? 1 : 0.97, anchor: anchor)
            .offset(y: landed ? 0 : drop)
            .onAppear {
                if reduceMotion { landed = true }
                else { withAnimation(StaminaMotion.enter) { landed = true } }
            }
    }
}

// MARK: - Brand mark

/// One thick rounded stroke forming an S ribbon. Used as the Stamina mark everywhere.
struct StaminaSRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.76, y: h * 0.29))
        p.addCurve(
            to: CGPoint(x: w * 0.26, y: h * 0.34),
            control1: CGPoint(x: w * 0.58, y: h * 0.13),
            control2: CGPoint(x: w * 0.27, y: h * 0.16)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.77, y: h * 0.63),
            control1: CGPoint(x: w * 0.25, y: h * 0.50),
            control2: CGPoint(x: w * 0.73, y: h * 0.44)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.27, y: h * 0.72),
            control1: CGPoint(x: w * 0.81, y: h * 0.84),
            control2: CGPoint(x: w * 0.43, y: h * 0.88)
        )
        return p
    }
}

struct StaminaLogo: View {
    var size: CGFloat = 38
    var withShadow: Bool = true
    var ribbonTrim: CGFloat = 1

    var body: some View {
        let radius = size * 0.27
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.staminaHeroTop, Color.staminaHeroBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: max(1, size * 0.035))
                .frame(width: size * 0.70, height: size * 0.70)
            StaminaSRibbon()
                .trim(from: 0, to: min(1, max(0, ribbonTrim)))
                .stroke(Color.staminaAccent, style: StrokeStyle(lineWidth: size * 0.155, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.66, height: size * 0.66)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: max(1, size * 0.018))
        )
        .shadow(color: withShadow ? Color.staminaInk.opacity(0.22) : .clear, radius: size * 0.09, x: 0, y: size * 0.05)
    }
}

struct StaminaAppIcon: View {
    var size: CGFloat = 1024
    var body: some View {
        let radius = size * 0.27
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color(red: 12.0 / 255.0, green: 42.0 / 255.0, blue: 32.0 / 255.0))
            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: size * 0.026)
                .frame(width: size * 0.70, height: size * 0.70)
            StaminaSRibbon()
                .stroke(Color.staminaAccent, style: StrokeStyle(lineWidth: size * 0.155, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.66, height: size * 0.66)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: max(1, size * 0.018))
        )
    }
}

struct StaminaBackground: View {
    var body: some View {
        ZStack {
            Color.staminaCanvas
            RadialGradient(
                colors: [Color.staminaAccent.opacity(0.16), Color.staminaAccent.opacity(0.0)],
                center: .topLeading,
                startRadius: 4,
                endRadius: 210
            )
        }
    }
}

/// Template NSImage for the menu bar: the S ribbon drawn with NSBezierPath.
enum StaminaBrand {
    static func menuBarImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let w = rect.width
            let h = rect.height
            let path = NSBezierPath()
            path.move(to: NSPoint(x: w * 0.76, y: h * (1 - 0.29)))
            path.curve(to: NSPoint(x: w * 0.26, y: h * (1 - 0.34)),
                       controlPoint1: NSPoint(x: w * 0.58, y: h * (1 - 0.13)),
                       controlPoint2: NSPoint(x: w * 0.27, y: h * (1 - 0.16)))
            path.curve(to: NSPoint(x: w * 0.77, y: h * (1 - 0.63)),
                       controlPoint1: NSPoint(x: w * 0.25, y: h * (1 - 0.50)),
                       controlPoint2: NSPoint(x: w * 0.73, y: h * (1 - 0.44)))
            path.curve(to: NSPoint(x: w * 0.27, y: h * (1 - 0.72)),
                       controlPoint1: NSPoint(x: w * 0.81, y: h * (1 - 0.84)),
                       controlPoint2: NSPoint(x: w * 0.43, y: h * (1 - 0.88)))
            path.lineWidth = 2.3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.setName("Stamina")
        return image
    }
}

// MARK: - Dials

/// A radial gauge: optional progress arc, optional markers, and arbitrary center content.
struct StaminaDial<Center: View>: View {
    var progress: Double?
    var size: CGFloat = 56
    var highlighted: Bool = false
    var markers: [Double] = []
    @ViewBuilder var center: () -> Center

    init(progress: Double? = nil, size: CGFloat = 56, highlighted: Bool = false, markers: [Double] = [], @ViewBuilder center: @escaping () -> Center) {
        self.progress = progress
        self.size = size
        self.highlighted = highlighted
        self.markers = markers
        self.center = center
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var ringWidth: CGFloat { max(3.2, size * 0.085) }

    var body: some View {
        let track = highlighted ? Color.white.opacity(0.15) : Color.staminaBorder
        ZStack {
            Circle()
                .fill(highlighted ? Color.white.opacity(0.07) : Color.staminaRecessed)
                .frame(width: size, height: size)
            Circle()
                .inset(by: ringWidth / 2)
                .stroke(track, lineWidth: ringWidth)
            if let progress = progress {
                let clamped = CGFloat(min(1, max(0, progress)))
                Circle()
                    .inset(by: ringWidth / 2)
                    .trim(from: 0, to: clamped)
                    .stroke(Color.staminaAccent, style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .transition(.opacity)
            }
            ForEach(Array(markers.enumerated()), id: \.offset) { _, marker in
                let clamped = CGFloat(min(1, max(0, marker)))
                Capsule()
                    .fill(Color.staminaAccent)
                    .frame(width: max(2, ringWidth * 0.55), height: ringWidth * 1.15)
                    .offset(y: -(size / 2 - ringWidth / 2))
                    .rotationEffect(.degrees(Double(clamped) * 360 - 90))
            }
            center()
        }
        .frame(width: size, height: size)
        .staminaAnimation(StaminaMotion.dial, value: progress)
        .staminaAnimation(StaminaMotion.state, value: highlighted)
        .staminaAnimation(StaminaMotion.dial, value: markers)
    }
}

// MARK: - Controls

/// A small renderer-friendly slider drawn in SwiftUI.
struct StaminaSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let span = max(0.001, range.upperBound - range.lowerBound)
            let fraction = CGFloat(min(1, max(0, (value - range.lowerBound) / span)))
            let knob: CGFloat = 18
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.staminaTextPrimary.opacity(0.11))
                    .frame(height: 5)
                Capsule()
                    .fill(isEnabled ? Color.staminaAccent : Color.staminaTextMuted.opacity(0.45))
                    .frame(width: max(5, width * fraction), height: 5)
                Circle()
                    .fill(Color.staminaSurface)
                    .frame(width: knob, height: knob)
                    .overlay(Circle().strokeBorder(Color.staminaInk.opacity(0.28), lineWidth: 1.5))
                    .shadow(color: Color.staminaInk.opacity(0.18), radius: 2, x: 0, y: 1)
                    .offset(x: max(0, min(width - knob, width * fraction - knob / 2)))
            }
            .frame(height: knob)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
                guard isEnabled else { return }
                let usable = max(1, width - knob)
                let f = min(1, max(0, (gesture.location.x - knob / 2) / usable))
                let raw = range.lowerBound + Double(f) * span
                let stepped = (raw / step).rounded() * step
                value = min(range.upperBound, max(range.lowerBound, stepped))
            })
            .opacity(isEnabled ? 1 : 0.55)
        }
        .frame(height: 22)
    }
}

/// A small, renderer-friendly switch drawn entirely in SwiftUI.
struct StaminaSwitch: View {
    @Binding var isOn: Bool
    var label: String
    var tint: Color = .staminaAccent
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: { $isOn.wrappedValue.toggle() }) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isOn ? tint : Color.staminaTextPrimary.opacity(0.15))
                    .frame(width: 38, height: 22)
                Circle()
                    .fill(Color.staminaSurface)
                    .frame(width: 18, height: 18)
                    .shadow(color: Color.staminaInk.opacity(0.22), radius: 1.5, x: 0, y: 1)
                    .offset(x: isOn ? 18 : 2)
            }
            .frame(width: 38, height: 22)
            .opacity(isEnabled ? 1 : 0.5)
            .staminaAnimation(StaminaMotion.toggle, value: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
        .help(isOn ? "On" : "Off")
    }
}

// MARK: - Button styles

struct StaminaIconButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.staminaTextSecondary)
            .frame(width: 28, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(configuration.isPressed ? Color.staminaRecessed : Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.staminaBorder, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.94) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
    }
}

struct StaminaChipButtonStyle: ButtonStyle {
    let selected: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Font.system(size: 11.5, weight: .semibold, design: .rounded))
            .foregroundStyle(selected ? Color.staminaInk : Color.staminaTextPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                    .fill(selected ? Color.staminaAccent : Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Color.staminaBorder, lineWidth: 1)
            )
            .opacity((configuration.isPressed ? 0.8 : 1) * (isEnabled ? 1 : 0.45))
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.97) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
            .staminaAnimation(StaminaMotion.tab, value: selected)
    }
}

struct StaminaPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Color.staminaInk)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.staminaAccent)
            )
            .opacity((configuration.isPressed ? 0.8 : 1) * (isEnabled ? 1 : 0.45))
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.96) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
    }
}

struct StaminaSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.staminaTextPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(configuration.isPressed ? Color.staminaRecessed : Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.staminaBorder, lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.97) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
    }
}

struct StaminaGhostButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.staminaTextSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(configuration.isPressed ? Color.staminaRecessed : Color.clear)
            )
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.95) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
    }
}

struct StaminaStatusButtonStyle: ButtonStyle {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Color.staminaInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(active ? Color(red: 0.95, green: 0.97, blue: 0.94) : Color.staminaAccent)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.96) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
            .staminaAnimation(StaminaMotion.state, value: active)
    }
}

struct StaminaModeButtonStyle: ButtonStyle {
    let selected: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(selected ? Color.white : Color.staminaTextSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                    .fill(selected ? Color.staminaInk : Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: StaminaLayout.chipRadius, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Color.staminaBorder, lineWidth: 1)
            )
            .opacity((configuration.isPressed ? 0.82 : 1) * (isEnabled ? 1 : 0.45))
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 1 : 0.97) : 1)
            .staminaAnimation(StaminaMotion.press, value: configuration.isPressed)
            .staminaAnimation(StaminaMotion.tab, value: selected)
    }
}

// MARK: - Surfaces

struct StaminaCardModifier: ViewModifier {
    var padding: CGFloat = 12
    var radius: CGFloat = StaminaLayout.cardRadius

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.staminaBorder, lineWidth: 1)
            )
    }
}

struct StaminaRowModifier: ViewModifier {
    var padding: CGFloat = 9
    var radius: CGFloat = StaminaLayout.rowRadius

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10)
            .padding(.vertical, padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.staminaSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.staminaBorder, lineWidth: 1)
            )
    }
}

struct StaminaHeroModifier: ViewModifier {
    let highlighted: Bool
    var padding: CGFloat = 11
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        highlighted
                            ? AnyShapeStyle(LinearGradient(colors: [Color.staminaHeroTop, Color.staminaHeroBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                            : AnyShapeStyle(Color.staminaSurface)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(highlighted ? Color.staminaAccent.opacity(0.28) : Color.staminaBorder, lineWidth: 1)
            )
            .shadow(color: highlighted ? Color.staminaInk.opacity(0.24) : .clear, radius: 10, x: 0, y: 5)
            .staminaAnimation(StaminaMotion.state, value: highlighted)
    }
}

extension View {
    func staminaCard(padding: CGFloat = 12, radius: CGFloat = StaminaLayout.cardRadius) -> some View {
        modifier(StaminaCardModifier(padding: padding, radius: radius))
    }

    func staminaRow(padding: CGFloat = 9, radius: CGFloat = StaminaLayout.rowRadius) -> some View {
        modifier(StaminaRowModifier(padding: padding, radius: radius))
    }

    func staminaHero(_ highlighted: Bool, padding: CGFloat = 11) -> some View {
        modifier(StaminaHeroModifier(highlighted: highlighted, padding: padding))
    }
}
