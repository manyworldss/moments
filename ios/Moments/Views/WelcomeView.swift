import SwiftUI

/// First-run welcome. A title card with places flipping on a board, then one
/// idea per screen, each showing the thing it describes.
struct WelcomeView: View {
    var onDone: () -> Void
    @Environment(ContentStore.self) private var store
    @State private var step = -1

    private let steps: [(eyebrow: String, title: String, body: String)] = [
        ("One a day", "One moment.\nOne place.\nOne year.",
         "Each day, Moments shows one moment from film, sport or music, and the place and year it happened. Everyone sees the same moment on the same day."),
        ("Every moment has a place", "Find where\nit happens.",
         "Each moment is shown on a map of the city where it happened, along with its coordinates."),
        ("See it as it was shot", "The shape\nof the frame.",
         "Each film is shown in the shape it was shot in, from 1.66:1 for In the Mood for Love to 2.76:1 for Sinners."),
        ("Privacy", "Nothing to\nsign up for.",
         "You don’t need an account, and nothing is tracked. Your passport is saved on this phone only."),
    ]

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if step == -1 {
                WorldDrift().ignoresSafeArea().transition(.opacity)
                titleCard.transition(.opacity)
            } else {
                stepView(step).id(step).transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
        }
        .foregroundStyle(Theme.ink)
        .sensoryFeedback(.selection, trigger: step)
    }

    private func next() {
        withAnimation(.smooth(duration: 0.45)) {
            if step < steps.count - 1 { step += 1 } else { onDone() }
        }
    }

    private var titleCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: 8) {
                    Circle().fill(Theme.red).frame(width: 10, height: 10)
                    Text("MOMENTS").font(.mono(15, bold: true)).tracking(2)
                }
                Spacer()
                Eyebrow(Date.now.formatted(.dateTime.day().month(.abbreviated).year()))
            }
            Spacer()
            Eyebrow("Now departing", color: Theme.red)
            FlapTicker(stops: store.schedule.map { "\(store.placeName($0)) \($0.year)".uppercased() }.filter { $0.count <= 16 })
                .padding(.vertical, 16)
            Text("Film, sport and music, pinned to the place it happened.")
                .font(.mono(28, bold: true, relativeTo: .largeTitle))
            Text("One moment a day: a short read and a map of where it happened. And a game with films and albums.")
                .font(.mono(15))
                .foregroundStyle(Theme.inkMute)
                .padding(.top, 12)
            Button(action: next) {
                Text("Take a trip →").pill(filled: true)
            }
            .buttonStyle(.plain)
            .padding(.top, 28)
        }
        .padding(Theme.gutter)
    }

    private func stepView(_ i: Int) -> some View {
        let s = steps[i]
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Eyebrow(String(format: "%02d / %02d", i + 1, steps.count))
                Spacer()
                Button("Skip", action: onDone).font(.mono(11, bold: true)).tracking(2).foregroundStyle(Theme.inkMute)
            }
            Spacer()
            Eyebrow(s.eyebrow, color: Theme.red)
            Text(s.title.uppercased()).font(.mono(34, bold: true, relativeTo: .largeTitle))
            Group {
                switch i {
                case 0: DayStrip()
                case 1: CityMapView(momentId: "in-the-mood-for-love-hong-kong-2000")
                case 2: RatioMorph()
                default: Ticket()
                }
            }
            .padding(.vertical, 8)
            Text(s.body).font(.mono(15)).foregroundStyle(Theme.inkMute).lineSpacing(4)
            Spacer()
            HStack {
                HStack(spacing: 6) {
                    ForEach(steps.indices, id: \.self) { k in
                        Capsule().fill(k <= i ? Theme.red : Theme.line).frame(width: 18, height: 3)
                    }
                }
                Spacer()
                Button(action: next) {
                    Text(i == steps.count - 1 ? "Take me there" : "Next").pill(filled: i == steps.count - 1)
                }
                .buttonStyle(.plain)
                .frame(width: 180)
            }
        }
        .padding(Theme.gutter)
    }
}

/// The dotted world sliding slowly behind the title, faint, looping around.
private struct WorldDrift: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            let t = tl.date.timeIntervalSince(start)
            Canvas { ctx, size in
                let w = World.shared
                let scale = size.height * 0.62 / w.rows
                let width = w.cols * scale
                let shift = CGFloat(t * 6).truncatingRemainder(dividingBy: width)
                for k in [-1.0, 0, 1] {
                    var c = ctx
                    c.translateBy(x: -shift + k * width, y: size.height * 0.12)
                    c.scaleBy(x: scale, y: scale)
                    c.fill(w.dots, with: .color(Theme.ink.opacity(0.13)))
                }
            }
        }
        .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
        .accessibilityHidden(true)
    }
}

/// Real places and years from the catalogue, one after another on a flap board.
struct FlapTicker: View {
    let stops: [String]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var n = 0
    @State private var changed = Date.now
    private static let flaps = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

    var body: some View {
        let width = stops.map(\.count).max() ?? 12
        TimelineView(.animation(minimumInterval: 0.04, paused: reduceMotion)) { tl in
            let tick = tl.date.timeIntervalSince(changed) / 0.04
            let stop = stops.isEmpty ? "" : stops[n % stops.count]
            let pad = (width - stop.count) / 2
            let text = Array((String(repeating: " ", count: pad) + stop).padding(toLength: width, withPad: " ", startingAt: 0))
            HStack(spacing: 2) {
                ForEach(0..<width, id: \.self) { i in
                    let c = text[i]
                    let landed = reduceMotion || tick >= Double(i) * 1.2 + 4
                    let ch = landed || c == " " ? c : Self.flaps[(Int(tick) * 7 + i * 13) % Self.flaps.count]
                    Text(String(ch))
                        .font(.mono(17, bold: true))
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(c == " " ? Theme.paperRaised.opacity(0.4) : Theme.paperRaised, in: .rect(cornerRadius: 2))
                        .overlay(Theme.paper.frame(height: 1))
                }
            }
        }
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.8))
                n += 1
                changed = .now
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Now departing")
    }
}

/// Today's date and the dates around it, like a reel counter.
private struct DayStrip: View {
    var body: some View {
        HStack(spacing: 6) {
            ForEach(-2...2, id: \.self) { d in
                let date = Calendar.current.date(byAdding: .day, value: d, to: .now)!
                VStack(spacing: 8) {
                    Text(date.formatted(.dateTime.month(.abbreviated).day()).uppercased()).font(.mono(10, bold: true))
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(Theme.ink, lineWidth: 1.5)
                        .background(d == 0 ? Theme.red : .clear, in: .rect(cornerRadius: 3))
                        .aspectRatio(3 / 4, contentMode: .fit)
                    Text(d == 0 ? "TODAY" : d < 0 ? "GONE" : "SOON").font(.mono(10, bold: true))
                        .foregroundStyle(d == 0 ? Theme.red : Theme.inkMute)
                }
                .opacity(d == 0 ? 1 : 0.45)
            }
        }
    }
}

/// One frame cycling through the app's films, each letterboxed to its own ratio.
private struct RatioMorph: View {
    @Environment(ContentStore.self) private var store
    @State private var k = 0

    var body: some View {
        let films: [Moment] = {
            var seen = Set<String>()
            return store.schedule.filter { $0.kind == .film }
                .sorted { $0.aspect < $1.aspect }
                .filter { seen.insert($0.film!.aspectRatio).inserted }
        }()
        let base = films.first?.aspect ?? 1.66
        let film = films.isEmpty ? nil : films[k % films.count]
        let bar = film.map { max(0, 1 - base / $0.aspect) / 2 } ?? 0
        GeometryReader { g in
            ZStack {
                Theme.paperRaised
                if let film, let url = store.stillURL(film.id) {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Theme.paperRaised }
                        .frame(width: g.size.width, height: g.size.height * (1 - 2 * bar))
                        .clipped()
                        .id(film.id)
                        .transition(.opacity)
                }
                VStack {
                    Theme.paper.frame(height: g.size.height * bar)
                    Spacer()
                    Theme.paper.frame(height: g.size.height * bar)
                }
                if let film {
                    Text("\(film.film!.aspectRatio) · \(film.title)")
                        .font(.mono(10, bold: true))
                        .padding(6)
                        .background(Theme.paper.opacity(0.7))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(.bottom, g.size.height * bar + 8)
                        .padding(.leading, 8)
                }
            }
        }
        .aspectRatio(base, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 2))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.2))
                withAnimation(.smooth(duration: 0.6)) { k += 1 }
            }
        }
    }
}

/// A cinema ticket stub for the privacy promise.
private struct Ticket: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ADMIT ONE").font(.mono(28, bold: true)).tracking(2)
            Text("NO ACCOUNT · NO TRACKING").font(.mono(11, bold: true)).tracking(2).foregroundStyle(Theme.red)
            Text("NO. 000001").font(.mono(10)).tracking(1.5).foregroundStyle(Theme.inkMute)
                .padding(.top, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) {
                    Line().stroke(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).frame(height: 1)
                }
        }
        .padding(22)
        .background(Theme.paperRaised, in: .rect(cornerRadius: 6))
        .overlay(alignment: .leading) { Circle().fill(Theme.paper).frame(width: 22).offset(x: -11) }
        .overlay(alignment: .trailing) { Circle().fill(Theme.paper).frame(width: 22).offset(x: 11) }
    }

    nonisolated private struct Line: Shape {
        func path(in r: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: 0)); $0.addLine(to: CGPoint(x: r.width, y: 0)) }
        }
    }
}
