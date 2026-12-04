import SwiftUI

/// How much the map gives away (the same levels as the web).
enum MapDetail {
    /// Streets, parks, water, stadiums and famous places, no names (the guess, before any miss).
    case bare
    /// The famous places named, the answer's own name blanked out (after one miss).
    case landmarks
    /// Zoomed out, with the towns around (after two misses).
    case wide
    /// Everything named (once the place is known).
    case full
}

/// A moment's city map, drawn the way the web draws it: land, water, parks,
/// streets, famous places and a breathing pin on the spot.
struct CityMapView: View {
    let momentId: String
    var detail: MapDetail = .full
    /// Words blanked out of names at the landmarks level: the answer's city, country and region.
    var hide: [String] = []

    @Environment(ContentStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shapes: MapShapes?
    @State private var shown = false
    @State private var pulled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Theme.paperRaised
                if let shapes {
                    if detail == .wide, let wide = shapes.wide {
                        wideMap(wide, size: shapes.size)
                    } else {
                        closeMap(shapes)
                    }
                }
            }
            .aspectRatio(600.0 / 420.0, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 2))
            if let shapes {
                Text(shapes.attribution)
                    .font(.mono(10, relativeTo: .caption2))
                    .foregroundStyle(Theme.inkMute)
            }
        }
        .task(id: momentId) {
            shapes = await store.map(momentId)
            withAnimation(reduceMotion ? .none : .smooth(duration: 0.7)) { shown = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Map of the place")
    }

    // MARK: The close-up

    private func closeMap(_ m: MapShapes) -> some View {
        ZStack {
            Canvas { ctx, size in
                let s = size.width / m.size.width
                var ctx = ctx
                ctx.scaleBy(x: s, y: s)
                MapPainter(detail: detail, hide: hide).drawClose(m, in: &ctx)
            }
            .opacity(shown ? 1 : 0)
            pin(at: m.dot, mapWidth: m.size.width)
        }
    }

    // MARK: The zoomed-out view

    /// Pulls back from the close-up (scaled up around the spot) to the area around.
    private func wideMap(_ w: MapShapes.WideShapes, size: CGSize) -> some View {
        ZStack {
            Canvas { ctx, sz in
                let s = sz.width / size.width
                var ctx = ctx
                ctx.scaleBy(x: s, y: s)
                if w.landBase { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.mapLand)) }
                ctx.fill(w.sea, with: .color(Theme.paper))
                ctx.fill(w.land, with: .color(Theme.mapLand))
                ctx.fill(w.water, with: .color(Theme.paper), style: FillStyle(eoFill: true))
                MapPainter().drawGrid(size, in: ctx)
                ctx.stroke(w.rivers, with: .color(Theme.paper.opacity(0.55)), lineWidth: 1.6)
                ctx.stroke(w.roads, with: .color(Theme.paper.opacity(0.92)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                // Where the close-up was.
                let fw = size.width / w.zoom, fh = size.height / w.zoom
                ctx.stroke(
                    Path(CGRect(x: size.width / 2 - fw / 2, y: size.height / 2 - fh / 2, width: fw, height: fh)),
                    with: .color(Theme.red), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                )
                for p in w.places {
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(Theme.paper))
                }
            }
            .overlay {
                // Town names fade in once the pull-back has settled.
                Canvas { ctx, sz in
                    let s = sz.width / size.width
                    var ctx = ctx
                    ctx.scaleBy(x: s, y: s)
                    for p in w.places {
                        let right = p.x > size.width / 2
                        MapPainter().drawLabel(p.name, at: CGPoint(x: p.x + (right ? -10 : 10), y: p.y), anchor: right ? .trailing : .leading, in: ctx)
                    }
                }
                .opacity(pulled ? 1 : 0)
                .animation(.easeOut(duration: 0.5).delay(reduceMotion ? 0 : 0.9), value: pulled)
            }
            .scaleEffect(pulled || reduceMotion ? 1 : w.zoom, anchor: UnitPoint(x: w.dot.x / size.width, y: w.dot.y / size.height))
            pin(at: w.dot, mapWidth: size.width)
        }
        .onAppear {
            withAnimation(.timingCurve(0.3, 0.6, 0.2, 1, duration: reduceMotion ? 0 : 1.1)) { pulled = true }
        }
    }

    // MARK: Shared pieces

    private func pin(at dot: CGPoint, mapWidth: CGFloat) -> some View {
        GeometryReader { g in
            let s = g.size.width / mapWidth
            Pin(reduceMotion: reduceMotion)
                .position(x: dot.x * s, y: dot.y * s)
                .scaleEffect(shown ? 1 : 0.2)
                .opacity(shown ? 1 : 0)
        }
    }

}

/// Draws a city map. Shared by the live map and the still pictures made for the widget.
struct MapPainter {
    var detail: MapDetail = .full
    var hide: [String] = []

    func drawClose(_ m: MapShapes, in ctx: inout GraphicsContext) {
        let frame = CGRect(origin: .zero, size: m.size)
        if m.landBase { ctx.fill(Path(frame), with: .color(Theme.mapLand)) }
        ctx.fill(m.sea, with: .color(Theme.paper))
        ctx.fill(m.land, with: .color(Theme.mapLand))
        ctx.fill(m.water, with: .color(Theme.paper), style: FillStyle(eoFill: true))
        drawGrid(m.size, in: ctx)

        ctx.fill(m.parks, with: .color(Theme.green.opacity(0.55)))
        ctx.fill(m.stadiums, with: .color(Theme.paper.opacity(0.5)))
        ctx.stroke(m.minor, with: .color(Theme.paper.opacity(0.42)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        ctx.stroke(m.rail, with: .color(Theme.paper.opacity(0.6)), style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
        ctx.stroke(m.major, with: .color(Theme.paper.opacity(0.92)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

        for l in m.landmarks {
            let diamond = Path(CGRect(x: -6, y: -6, width: 12, height: 12))
                .applying(CGAffineTransform(rotationAngle: .pi / 4))
                .applying(CGAffineTransform(translationX: l.x, y: l.y))
            ctx.fill(diamond, with: .color(Theme.red))
            ctx.stroke(diamond, with: .color(Theme.paper), lineWidth: 1.5)
        }
        guard detail != .bare else { return }
        let names = m.landmarks.map { l in
            (point: CGPoint(x: l.x, y: l.y), text: short(detail == .full ? l.name : blank(l.name, hide)))
        }
        placeLabels(names, size: m.size, dot: m.dot, in: ctx)
    }

    func drawGrid(_ size: CGSize, in ctx: GraphicsContext) {
        var grid = Path()
        for x in stride(from: 0, through: size.width, by: 15) {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: 0, through: size.height, by: 15) {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.stroke(grid, with: .color(Theme.paper.opacity(0.16)), lineWidth: 0.8)
    }

    /// Puts each name beside its marker without covering another name or the pin:
    /// right, left, above or below, whichever fits first. A name with nowhere to
    /// go is left off (its marker still shows). Landmarks arrive most important first.
    func placeLabels(_ items: [(point: CGPoint, text: String)], size: CGSize, dot: CGPoint, in ctx: GraphicsContext) {
        var taken = [CGRect(x: dot.x - 14, y: dot.y - 14, width: 28, height: 28)]
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
        for it in items {
            let sz = ctx.resolve(labelText(it.text, Theme.ink)).measure(in: CGSize(width: 600, height: 60))
            let p = it.point
            let tries: [(CGRect, CGPoint, UnitPoint)] = [
                (CGRect(x: p.x + 11, y: p.y - sz.height / 2, width: sz.width, height: sz.height), CGPoint(x: p.x + 11, y: p.y), .leading),
                (CGRect(x: p.x - 11 - sz.width, y: p.y - sz.height / 2, width: sz.width, height: sz.height), CGPoint(x: p.x - 11, y: p.y), .trailing),
                (CGRect(x: p.x - sz.width / 2, y: p.y - 12 - sz.height, width: sz.width, height: sz.height), CGPoint(x: p.x, y: p.y - 12), .bottom),
                (CGRect(x: p.x - sz.width / 2, y: p.y + 12, width: sz.width, height: sz.height), CGPoint(x: p.x, y: p.y + 12), .top),
            ]
            guard let hit = tries.first(where: { bounds.contains($0.0) && !taken.contains(where: $0.0.intersects) }) else { continue }
            taken.append(hit.0)
            drawLabel(it.text, at: hit.1, anchor: hit.2, in: ctx)
        }
    }

    func labelText(_ s: String, _ color: Color) -> Text {
        Text(s.uppercased()).font(.custom("Menlo-Bold", size: 18)).foregroundStyle(color)
    }

    /// A name with a paper halo around it, so it reads over the streets.
    func drawLabel(_ s: String, at p: CGPoint, anchor: UnitPoint, in ctx: GraphicsContext) {
        let halo = ctx.resolve(labelText(s, Theme.paper))
        for (dx, dy) in [(-2.2, 0.0), (2.2, 0), (0, -2.2), (0, 2.2), (-1.6, -1.6), (1.6, 1.6), (-1.6, 1.6), (1.6, -1.6)] {
            ctx.draw(halo, at: CGPoint(x: p.x + dx, y: p.y + dy), anchor: anchor)
        }
        ctx.draw(ctx.resolve(labelText(s, Theme.ink)), at: p, anchor: anchor)
    }

    /// The pin, drawn flat (the live map animates its own).
    func drawPin(at p: CGPoint, in ctx: GraphicsContext) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)), with: .color(Theme.red.opacity(0.28)))
        let dot = Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14))
        ctx.fill(dot, with: .color(Theme.red))
        ctx.stroke(dot, with: .color(Theme.paper), lineWidth: 2.5)
    }
}

/// "Hiroshima Castle" with hide ["Hiroshima"] → "▢▢▢ Castle". Whole words only.
func blank(_ name: String, _ hide: [String]) -> String {
    hide.reduce(name) { n, word in
        guard word.count >= 3 else { return n }
        let pattern = "(^|[^\\p{L}])\(NSRegularExpression.escapedPattern(for: word))(?=$|[^\\p{L}])"
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return n }
        return re.stringByReplacingMatches(in: n, range: NSRange(n.startIndex..., in: n), withTemplate: "$1▢▢▢")
    }
}

/// Long names run off the map; keep the first few words.
private func short(_ n: String) -> String {
    guard n.count > 26 else { return n }
    let cut = String(n.prefix(25))
    return (cut.range(of: #"\s+\S*$"#, options: .regularExpression).map { String(cut[..<$0.lowerBound]) } ?? cut) + "…"
}

/// The words to blank out of landmark names for a moment: its city, country
/// and region, whole and word by word.
func hiddenWords(_ m: Moment) -> [String] {
    [m.place.cityName, m.place.country, m.place.region ?? ""].flatMap { n in
        [n] + n.split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init)
    }
}

/// The red dot with a slow breathing halo.
private struct Pin: View {
    let reduceMotion: Bool
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.red.opacity(0.28))
                .frame(width: 32, height: 32)
                .scaleEffect(breathe ? 1.35 : 1)
            Circle()
                .fill(Theme.red)
                .stroke(Theme.paper, lineWidth: 2.5)
                .frame(width: 14, height: 14)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever()) { breathe = true }
        }
    }
}

/// The year as a film counter: each digit rolls up into place, one after another.
struct YearRoll: View {
    let year: Int
    /// Two stacked pairs (beside a map) or one row.
    var stacked = false
    var size: CGFloat = 56

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rolled = false

    var body: some View {
        let digits = String(format: "%04d", year).compactMap { $0.wholeNumberValue }
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .trailing, spacing: -size * 0.1)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(stacked ? [0, 2] : [0], id: \.self) { start in
                HStack(spacing: 0) {
                    ForEach(start..<(stacked ? start + 2 : 4), id: \.self) { i in
                        digit(digits[i], index: i)
                    }
                }
            }
        }
        .font(.mono(size, bold: true, relativeTo: .largeTitle))
        .onAppear {
            withAnimation(reduceMotion ? .none : .default) { rolled = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Set in \(String(year))")
    }

    private func digit(_ d: Int, index: Int) -> some View {
        let h = size * 1.05
        return VStack(spacing: 0) {
            ForEach(0..<20, id: \.self) { n in
                Text(String(n % 10)).frame(height: h)
            }
        }
        .offset(y: -h * CGFloat(rolled ? 10 + d : 0))
        .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2).delay(0.12 * Double(index)), value: rolled)
        .frame(height: h, alignment: .top)
        .clipped()
    }
}
