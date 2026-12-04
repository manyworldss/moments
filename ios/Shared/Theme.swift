import SwiftUI

/// The same paper, ink and brick red as the web app (web/src/styles/tokens.css, dark).
enum Theme {
    static let paper = Color(hex: 0x0A0907)
    static let paperRaised = Color(hex: 0x14110E)
    static let ink = Color(hex: 0xEFEAD9)
    static let inkMute = Color(hex: 0x9C9484)
    static let line = Color(hex: 0x2A241F)
    static let red = Color(hex: 0xD9552F)
    static let green = Color(hex: 0x8F9C50)
    static let blue = Color(hex: 0x8EA7D6)
    static let mapLand = Color(hex: 0xA8A090)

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
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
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
