import SwiftUI

/// The same paper, ink and brick red as the web app (web/src/styles/tokens.css),
/// in both modes. Paper and ink swap in light mode; the accents darken so text
/// in them stays readable on light paper.
enum Theme {
    static let paper = Color(dark: 0x0A0907, light: 0xEFEAD9)
    static let paperRaised = Color(dark: 0x14110E, light: 0xE5DFCB)
    static let ink = Color(dark: 0xEFEAD9, light: 0x1A1614)
    static let inkMute = Color(dark: 0x9C9484, light: 0x6B6258)
    static let line = Color(dark: 0x2A241F, light: 0xCFC7B2)
    static let red = Color(dark: 0xD9552F, light: 0xB23A1B)
    static let green = Color(dark: 0x8F9C50, light: 0x56652A)
    static let blue = Color(dark: 0x8EA7D6, light: 0x3A5A8C)
    /// City maps: dimmed in dark mode so they don't glare at night.
    static let mapLand = Color(dark: 0xA8A090, light: 0x262A1A)

    static let gutter: CGFloat = 24

    /// Film is red, sport olive, music blue, as on the web. Takes the raw kind
    /// ("film") so the widget can use it without the app's models.
    static func color(kind: String) -> Color {
        switch kind {
        case "sport": green
        case "music": blue
        default: red
        }
    }
}

extension Color {
    /// A colour that follows light and dark mode. SwiftUI may work out which
    /// one on a background thread, so the choosing must not be tied to the
    /// main thread (it was, and that crashed the app mid-game).
    nonisolated init(dark: UInt32, light: UInt32) {
        let d = UIColor(hex: dark), l = UIColor(hex: light)
        self.init(uiColor: UIColor { @Sendable traits in traits.userInterfaceStyle == .light ? l : d })
    }

    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension UIColor {
    nonisolated convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Font {
    /// Menlo comes from the same Bitstream Vera family as the DejaVu Sans Mono
    /// the web app uses, and ships with iOS. Scales with Dynamic Type.
    static func mono(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "Menlo-Bold" : "Menlo-Regular", size: size, relativeTo: style)
    }
}

/// The small tracked uppercase label used all over the app ("TODAY'S MOMENT").
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.inkMute

    init(_ text: String, color: Color = Theme.inkMute) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.mono(11, bold: true, relativeTo: .caption))
            .tracking(2)
            .foregroundStyle(color)
    }
}

/// A screen's base: paper behind everything, ink text.
struct Paper: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Theme.ink)
            .background(Theme.paper.ignoresSafeArea())
            .toolbarBackground(Theme.paper, for: .navigationBar)
    }
}

extension View {
    func paper() -> some View { modifier(Paper()) }
}

extension Text {
    /// The web's pill button: outlined, or filled in ink.
    func pill(filled: Bool = false) -> some View {
        self.font(.mono(13, bold: true))
            .tracking(1)
            .textCase(.uppercase)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .background(filled ? Theme.ink : .clear, in: .capsule)
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
            .contentShape(.capsule)
    }
}
