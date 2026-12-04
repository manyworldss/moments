import SwiftUI
import WidgetKit

/// The widget's drawing, for every size. Before the guess is played it shows
/// only the unnamed map and the year; after, the moment.
struct TodayWidgetView: View {
    let day: WidgetFeed.Day?
    let family: WidgetFamily
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let day {
                switch family {
                case .accessoryInline: inline(day)
                case .accessoryCircular: circular(day)
                case .accessoryRectangular: rectangular(day)
                case .systemMedium: medium(day)
                case .systemLarge: large(day)
                default: small(day)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("MOMENTS").font(.mono(12, bold: true)).tracking(2).foregroundStyle(Theme.red)
                    Text("Open Take a Trip to see today’s moment.").font(.mono(12)).foregroundStyle(Theme.ink)
                }
            }
        }
        .widgetURL(day.map(WidgetFeed.link(for:)))
    }

    // MARK: Lock Screen

    private func inline(_ d: WidgetFeed.Day) -> some View {
        Text(d.played ? "\(d.title) · \(String(d.year))" : "Where is this? · \(String(d.year))")
    }

    private func circular(_ d: WidgetFeed.Day) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(d.played ? "✓" : "#\(d.number)").font(.mono(10, bold: true))
                Text(String(d.year).prefix(2)).font(.mono(15, bold: true))
                Text(String(d.year).suffix(2)).font(.mono(15, bold: true))
            }
        }
    }

    private func rectangular(_ d: WidgetFeed.Day) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("MOMENTS #\(d.number)").font(.mono(10, bold: true)).tracking(1.2).widgetAccentable()
            if d.played {
                Text(d.title).font(.mono(13, bold: true)).lineLimit(1)
                Text("\(d.place) / \(String(d.year))").font(.mono(11)).lineLimit(1)
            } else {
                Text("Where is this?").font(.mono(13, bold: true))
                Text("No names. From \(String(d.year)).").font(.mono(11)).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Home Screen

    private func small(_ d: WidgetFeed.Day) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            header(d)
            map(d).frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 1) {
                Text(d.played ? d.title.uppercased() : "WHERE IS THIS?").font(.mono(11, bold: true)).lineLimit(1)
                Text(d.played ? "\(d.place), \(String(d.year))" : String(d.year))
                    .font(.mono(10)).foregroundStyle(Theme.inkMute).lineLimit(1)
            }
        }
        .foregroundStyle(Theme.ink)
    }

    private func medium(_ d: WidgetFeed.Day) -> some View {
        HStack(spacing: 12) {
            map(d)
            VStack(alignment: .leading, spacing: 4) {
                header(d)
                Spacer(minLength: 0)
                Text(d.played ? d.title.uppercased() : "WHERE IS THIS?")
                    .font(.mono(15, bold: true))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(d.played ? "\(d.place), \(String(d.year))" : String(d.year))
                    .font(.mono(d.played ? 11 : 22, bold: !d.played))
                    .foregroundStyle(d.played ? Theme.inkMute : Theme.ink)
                Text(d.played ? result(d) : "Guess the place →")
                    .font(.mono(10, bold: true))
                    .foregroundStyle(Theme.red)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.ink)
    }

    private func large(_ d: WidgetFeed.Day) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            header(d)
            map(d)
            Text(d.played ? d.title.uppercased() : "WHERE IS THIS?")
                .font(.mono(20, bold: true))
                .lineLimit(2)
            HStack {
                Text(d.played ? "\(d.place), \(d.country) / \(String(d.year))" : "A map with no names, from \(String(d.year)).")
                    .font(.mono(12))
                    .foregroundStyle(Theme.inkMute)
                Spacer()
            }
            Spacer(minLength: 0)
            Text(d.played ? result(d) : "Three tries. Tap to play →")
                .font(.mono(11, bold: true))
                .foregroundStyle(Theme.red)
        }
        .foregroundStyle(Theme.ink)
    }

    private func header(_ d: WidgetFeed.Day) -> some View {
        HStack(spacing: 6) {
            Circle().fill(d.played ? Theme.color(kind: d.kind) : Theme.red).frame(width: 6, height: 6)
            Text("MOMENTS #\(d.number)").font(.mono(9, bold: true)).tracking(1.2).foregroundStyle(Theme.inkMute)
                .lineLimit(1)
        }
    }

    private func result(_ d: WidgetFeed.Day) -> String {
        d.solved ? "You got it in \(d.tries). See the moment →" : "See the moment →"
    }

    /// The map picture the app drew, cropped to fill the space and kept
    /// centred on the pin as far as the picture allows.
    private func map(_ d: WidgetFeed.Day) -> some View {
        GeometryReader { g in
            if let url = WidgetFeed.mapURL(d.id, light: scheme == .light), let image = UIImage(contentsOfFile: url.path()) {
                let s = max(g.size.width / image.size.width, g.size.height / image.size.height)
                let w = image.size.width * s, h = image.size.height * s
                let px = (d.pin?[0] ?? 0.5) * w, py = (d.pin?[1] ?? 0.5) * h
                let x = min(0, max(g.size.width - w, g.size.width / 2 - px))
                let y = min(0, max(g.size.height - h, g.size.height / 2 - py))
                Image(uiImage: image)
                    .resizable()
                    .frame(width: w, height: h)
                    .offset(x: x, y: y)
            } else {
                Theme.paperRaised
            }
        }
        .clipShape(.rect(cornerRadius: 4))
    }
}

#if DEBUG
/// Every widget size side by side, for checking the design in the simulator
/// (launch the app with -widgets YES).
struct WidgetGallery: View {
    @State private var day: WidgetFeed.Day = {
        var d = WidgetFeed.load()?.days.first ?? .sample
        if UserDefaults.standard.bool(forKey: "unplayed") { d.played = false }
        return d
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Toggle("Played", isOn: Binding(get: { day.played }, set: { day.played = $0; day.solved = $0; day.tries = $0 ? 2 : 0 }))
                    .font(.mono(12))
                HStack(spacing: 16) {
                    tile(.systemSmall, w: 170, h: 170)
                    VStack(spacing: 10) {
                        tile(.accessoryCircular, w: 72, h: 72, lock: true)
                        tile(.accessoryInline, w: 170, h: 24, lock: true)
                    }
                }
                tile(.accessoryRectangular, w: 172, h: 76, lock: true)
                tile(.systemMedium, w: 364, h: 170)
                tile(.systemLarge, w: 364, h: 382)
            }
            .padding(16)
        }
        .background(Color(hex: 0x3A3F55))
        .foregroundStyle(.white)
    }

    private func tile(_ f: WidgetFamily, w: CGFloat, h: CGFloat, lock: Bool = false) -> some View {
        TodayWidgetView(day: day, family: f)
            .padding(lock ? 6 : 16)
            .frame(width: w, height: h)
            .background(lock ? Color.white.opacity(0.18) : Theme.paper, in: .rect(cornerRadius: lock ? 12 : 22))
            .foregroundStyle(lock ? .white : Theme.ink)
    }
}
#endif
