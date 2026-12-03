import SwiftUI

/// A moment's city map, drawn the way the web draws it: land, water, parks,
/// streets, famous places and a breathing pin on the spot.
struct CityMapView: View {
    let momentId: String
    var showNames = true

    @Environment(ContentStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shapes: MapShapes?
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Theme.paperRaised
                if let shapes {
                    Canvas { ctx, size in draw(shapes, in: ctx, size: size) }
                        .opacity(shown ? 1 : 0)
                    GeometryReader { g in
                        let s = g.size.width / shapes.size.width
                        Pin(reduceMotion: reduceMotion)
                            .position(x: shapes.dot.x * s, y: shapes.dot.y * s)
                            .scaleEffect(shown ? 1 : 0.2, anchor: .center)
                            .opacity(shown ? 1 : 0)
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

    private func draw(_ m: MapShapes, in ctx: GraphicsContext, size: CGSize) {
        var ctx = ctx
        let s = size.width / m.size.width
        ctx.scaleBy(x: s, y: s)
        let frame = CGRect(origin: .zero, size: m.size)

        if m.landBase { ctx.fill(Path(frame), with: .color(Theme.mapLand)) }
        ctx.fill(m.sea, with: .color(Theme.paper))
        ctx.fill(m.land, with: .color(Theme.mapLand))
        ctx.fill(m.water, with: .color(Theme.paper), style: FillStyle(eoFill: true))

        // The faint grid, every 15 units.
        var grid = Path()
        for x in stride(from: 0, through: m.size.width, by: 15) {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: m.size.height))
        }
        for y in stride(from: 0, through: m.size.height, by: 15) {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: m.size.width, y: y))
        }
        ctx.stroke(grid, with: .color(Theme.paper.opacity(0.16)), lineWidth: 0.8)

        ctx.fill(m.parks, with: .color(Theme.green.opacity(0.55)))
        ctx.fill(m.stadiums, with: .color(Theme.paper.opacity(0.5)))

        let road = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
        ctx.stroke(m.minor, with: .color(Theme.paper.opacity(0.42)), style: road)
        ctx.stroke(m.rail, with: .color(Theme.paper.opacity(0.6)), style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
        ctx.stroke(m.major, with: .color(Theme.paper.opacity(0.92)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

        for l in m.landmarks {
            let diamond = Path(CGRect(x: -6, y: -6, width: 12, height: 12))
                .applying(CGAffineTransform(rotationAngle: .pi / 4))
                .applying(CGAffineTransform(translationX: l.x, y: l.y))
            ctx.fill(diamond, with: .color(Theme.red))
            ctx.stroke(diamond, with: .color(Theme.paper), lineWidth: 1.5)
        }
        if showNames { drawLabels(m, in: ctx) }
    }

    /// Names beside the famous places, outlined in paper so they read over streets.
    /// Tries right, left, above, below; drops a name that can't fit without overlapping.
    private func drawLabels(_ m: MapShapes, in ctx: GraphicsContext) {
        var taken = [CGRect(x: m.dot.x - 18, y: m.dot.y - 18, width: 36, height: 36)]
        for l in m.landmarks {
            let name = l.name.count > 26 ? String(l.name.prefix(25)) + "…" : l.name
            let text = Text(name.uppercased()).font(.custom("Menlo-Bold", size: 17))
            let resolved = ctx.resolve(text.foregroundStyle(Theme.ink))
            let sz = resolved.measure(in: CGSize(width: 600, height: 40))
            let candidates = [
                CGRect(x: l.x + 12, y: l.y - sz.height / 2, width: sz.width, height: sz.height),
                CGRect(x: l.x - 12 - sz.width, y: l.y - sz.height / 2, width: sz.width, height: sz.height),
                CGRect(x: l.x - sz.width / 2, y: l.y - 12 - sz.height, width: sz.width, height: sz.height),
                CGRect(x: l.x - sz.width / 2, y: l.y + 12, width: sz.width, height: sz.height),
            ]
            let bounds = CGRect(origin: .zero, size: m.size)
            guard let r = candidates.first(where: { c in bounds.contains(c) && !taken.contains { $0.intersects(c) } }) else { continue }
            taken.append(r)
            // Halo: the text drawn a few times in paper around itself.
            let halo = ctx.resolve(text.foregroundStyle(Theme.paper))
            for (dx, dy) in [(-2.0, 0.0), (2, 0), (0, -2), (0, 2), (-1.5, -1.5), (1.5, 1.5), (-1.5, 1.5), (1.5, -1.5)] {
                ctx.draw(halo, in: r.offsetBy(dx: dx, dy: dy))
            }
            ctx.draw(resolved, in: r)
        }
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
