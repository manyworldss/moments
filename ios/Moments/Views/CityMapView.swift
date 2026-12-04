import SwiftUI

/// A moment's city map, drawn the way the web draws it: land, water, parks,
/// streets, famous places and a breathing pin on the spot. Landmark and
/// street names are written at a fixed size on screen, so zooming in shows
/// more of them rather than bigger ones.
///
/// Small, it's a picture (on Today and the moment page). With `explore`, it
/// fills its space and you can pinch, drag and double-tap around it.
struct CityMapView: View {
    let momentId: String
    var explore = false

    @Environment(ContentStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shapes: MapShapes?
    @State private var shown = false

    var body: some View {
        Group {
            if explore {
                ZStack {
                    Theme.paperRaised
                    if let shapes { MapExplorer(shapes: shapes) }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ZStack {
                        Theme.paperRaised
                        if let shapes {
                            GeometryReader { g in
                                let view = MapViewport(map: shapes.size, view: g.size, fill: false, zoom: 1, center: CGPoint(x: shapes.size.width / 2, y: shapes.size.height / 2))
                                MapLayers(shapes: shapes, viewport: view, reduceMotion: reduceMotion)
                            }
                            .opacity(shown ? 1 : 0)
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
            }
        }
        .task(id: momentId) {
            shapes = await store.map(momentId)
            withAnimation(reduceMotion ? .none : .smooth(duration: 0.7)) { shown = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Map of the place")
    }
}

/// Where the map sits in the view: how far in, and which map point is in the middle.
struct MapViewport: Equatable {
    let map: CGSize
    let view: CGSize
    /// Fill the view (cropping the map), or fit its width.
    let fill: Bool
    var zoom: CGFloat
    var center: CGPoint

    static let maxZoom: CGFloat = 8

    /// Screen points per map unit at zoom 1.
    var base: CGFloat {
        fill ? max(view.width / map.width, view.height / map.height) : view.width / map.width
    }
    var scale: CGFloat { base * zoom }

    func toScreen(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x - center.x) * scale + view.width / 2, y: (p.y - center.y) * scale + view.height / 2)
    }

    func toMap(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x - view.width / 2) / scale + center.x, y: (p.y - view.height / 2) / scale + center.y)
    }

    /// Keeps the view inside the map.
    func clamped() -> MapViewport {
        var v = self
        v.zoom = min(Self.maxZoom, max(1, zoom))
        let hw = view.width / 2 / v.scale, hh = view.height / 2 / v.scale
        v.center.x = hw * 2 >= map.width ? map.width / 2 : min(map.width - hw, max(hw, center.x))
        v.center.y = hh * 2 >= map.height ? map.height / 2 : min(map.height - hh, max(hh, center.y))
        return v
    }
}

/// The map, its names and the pin, for one viewport. Animatable, so a zoom
/// or a move glides instead of jumping.
private struct MapLayers: View, Animatable {
    let shapes: MapShapes
    var viewport: MapViewport
    let reduceMotion: Bool

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(viewport.zoom, AnimatablePair(viewport.center.x, viewport.center.y)) }
        set {
            viewport.zoom = newValue.first
            viewport.center = CGPoint(x: newValue.second.first, y: newValue.second.second)
        }
    }

    var body: some View {
        let v = viewport
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                var map = ctx
                map.translateBy(x: v.view.width / 2, y: v.view.height / 2)
                map.scaleBy(x: v.scale, y: v.scale)
                map.translateBy(x: -v.center.x, y: -v.center.y)
                // Lines thicken a little as you zoom in, not in step with it.
                MapPainter(lineScale: 1 / sqrt(v.zoom)).drawClose(shapes, in: &map)
                MapPainter().drawNames(shapes, viewport: v, in: ctx)
            }
            Pin(reduceMotion: reduceMotion)
                .position(v.toScreen(shapes.dot))
        }
        .frame(width: v.view.width, height: v.view.height)
    }
}

/// The full-size map you can move around: pinch, drag, double-tap to go in,
/// and buttons to zoom and come back to the pin.
private struct MapExplorer: View {
    let shapes: MapShapes

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zoom: CGFloat = 1
    @State private var center: CGPoint?
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag: CGSize = .zero
    @State private var bump = 0

    var body: some View {
        GeometryReader { g in
            let v = viewport(g.size)
            MapLayers(shapes: shapes, viewport: v, reduceMotion: reduceMotion)
                .scaleEffect(pinch)
                .offset(drag)
                .contentShape(.rect)
                .gesture(
                    SimultaneousGesture(
                        MagnifyGesture()
                            .updating($pinch) { value, state, _ in state = value.magnification }
                            .onEnded { value in commit(g.size, zoomBy: value.magnification, move: .zero) },
                        DragGesture(minimumDistance: 2)
                            .updating($drag) { value, state, _ in state = value.translation }
                            .onEnded { value in commit(g.size, zoomBy: 1, move: value.translation) }
                    )
                )
                .simultaneousGesture(
                    SpatialTapGesture(count: 2).onEnded { tap in
                        zoomIn(g.size, at: tap.location, by: 2)
                    }
                )
                .overlay(alignment: .bottomTrailing) { controls(g.size) }
                .sensoryFeedback(.selection, trigger: bump)
        }
        .clipped()
    }

    private func viewport(_ size: CGSize) -> MapViewport {
        MapViewport(map: shapes.size, view: size, fill: true, zoom: zoom, center: center ?? shapes.dot).clamped()
    }

    /// Makes a finished pinch or drag permanent.
    private func commit(_ size: CGSize, zoomBy m: CGFloat, move d: CGSize) {
        var v = viewport(size)
        v.center = CGPoint(x: v.center.x - d.width / v.scale, y: v.center.y - d.height / v.scale)
        v.zoom *= m
        v = v.clamped()
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            zoom = v.zoom
            center = v.center
        }
    }

    /// Zooms keeping the tapped spot under the finger.
    private func zoomIn(_ size: CGSize, at point: CGPoint, by factor: CGFloat) {
        var v = viewport(size)
        let spot = v.toMap(point)
        v.zoom = min(MapViewport.maxZoom, v.zoom * factor)
        v.center = CGPoint(x: spot.x - (point.x - size.width / 2) / v.scale, y: spot.y - (point.y - size.height / 2) / v.scale)
        v = v.clamped()
        bump += 1
        withAnimation(reduceMotion ? .none : .smooth(duration: 0.45)) {
            zoom = v.zoom
            center = v.center
        }
    }

    private func controls(_ size: CGSize) -> some View {
        VStack(spacing: 10) {
            button("plus", "Zoom in") { zoomIn(size, at: CGPoint(x: size.width / 2, y: size.height / 2), by: 1.8) }
            button("minus", "Zoom out") { zoomIn(size, at: CGPoint(x: size.width / 2, y: size.height / 2), by: 1 / 1.8) }
            button("location.fill", "Back to the pin") {
                bump += 1
                withAnimation(reduceMotion ? .none : .smooth(duration: 0.6)) {
                    zoom = 1
                    center = shapes.dot
                }
            }
        }
        .padding(16)
        .padding(.bottom, 24)
    }

    private func button(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 46, height: 46)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(label)
    }
}

/// Draws a city map. Shared by the live map and the still pictures made for the widget.
struct MapPainter {
    /// Multiplies line widths (smaller when zoomed in, so lines don't balloon).
    var lineScale: CGFloat = 1
    /// Draw the landmark markers in map units (the still pictures); live maps
    /// draw them on screen at a fixed size, with their names.
    var markers = false

    func drawClose(_ m: MapShapes, in ctx: inout GraphicsContext) {
        let k = lineScale
        let frame = CGRect(origin: .zero, size: m.size)
        if m.landBase { ctx.fill(Path(frame), with: .color(Theme.mapLand)) }
        ctx.fill(m.sea, with: .color(Theme.paper))
        ctx.fill(m.land, with: .color(Theme.mapLand))
        ctx.fill(m.water, with: .color(Theme.paper), style: FillStyle(eoFill: true))
        drawGrid(m.size, lineWidth: 0.8 * k, in: ctx)

        ctx.fill(m.parks, with: .color(Theme.green.opacity(0.55)))
        ctx.fill(m.stadiums, with: .color(Theme.paper.opacity(0.5)))
        ctx.stroke(m.minor, with: .color(Theme.paper.opacity(0.42)), style: StrokeStyle(lineWidth: 1 * k, lineCap: .round, lineJoin: .round))
        ctx.stroke(m.rail, with: .color(Theme.paper.opacity(0.6)), style: StrokeStyle(lineWidth: 1.4 * k, dash: [5 * k, 4 * k]))
        ctx.stroke(m.major, with: .color(Theme.paper.opacity(0.92)), style: StrokeStyle(lineWidth: 2.4 * k, lineCap: .round, lineJoin: .round))

        if markers {
            for l in m.landmarks { drawMarker(at: CGPoint(x: l.x, y: l.y), size: 12, in: ctx) }
        }
    }

    func drawGrid(_ size: CGSize, lineWidth: CGFloat = 0.8, in ctx: GraphicsContext) {
        var grid = Path()
        for x in stride(from: 0, through: size.width, by: 15) {
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: 0, through: size.height, by: 15) {
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.stroke(grid, with: .color(Theme.paper.opacity(0.16)), lineWidth: lineWidth)
    }

    func drawMarker(at p: CGPoint, size: CGFloat, in ctx: GraphicsContext) {
        let diamond = Path(CGRect(x: -size / 2, y: -size / 2, width: size, height: size))
            .applying(CGAffineTransform(rotationAngle: .pi / 4))
            .applying(CGAffineTransform(translationX: p.x, y: p.y))
        ctx.fill(diamond, with: .color(Theme.red))
        ctx.stroke(diamond, with: .color(Theme.paper), lineWidth: 1.2)
    }

    /// Landmarks (markers and names), then as many street names as fit
    /// without crowding: each written along its street, only where the
    /// stretch is long enough on screen to hold it. Zooming in makes more fit.
    func drawNames(_ m: MapShapes, viewport v: MapViewport, in ctx: GraphicsContext) {
        let bounds = CGRect(origin: .zero, size: v.view).insetBy(dx: 2, dy: 2)
        let pin = v.toScreen(m.dot)
        var taken = [CGRect(x: pin.x - 12, y: pin.y - 12, width: 24, height: 24)]

        // Landmarks: always their markers; names where there's room.
        let landmarkSize: CGFloat = v.view.width > 500 ? 12 : 10.5
        var names: [(CGPoint, String)] = []
        for l in m.landmarks {
            let p = v.toScreen(CGPoint(x: l.x, y: l.y))
            guard bounds.insetBy(dx: -8, dy: -8).contains(p) else { continue }
            drawMarker(at: p, size: 8, in: ctx)
            taken.append(CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12))
            names.append((p, short(l.name)))
        }
        for (p, text) in names {
            let resolved = ctx.resolve(label(text, size: landmarkSize, bold: true, Theme.ink))
            let sz = resolved.measure(in: CGSize(width: 400, height: 40))
            let tries: [(CGRect, CGPoint, UnitPoint)] = [
                (CGRect(x: p.x + 8, y: p.y - sz.height / 2, width: sz.width, height: sz.height), CGPoint(x: p.x + 8, y: p.y), .leading),
                (CGRect(x: p.x - 8 - sz.width, y: p.y - sz.height / 2, width: sz.width, height: sz.height), CGPoint(x: p.x - 8, y: p.y), .trailing),
                (CGRect(x: p.x - sz.width / 2, y: p.y - 9 - sz.height, width: sz.width, height: sz.height), CGPoint(x: p.x, y: p.y - 9), .bottom),
                (CGRect(x: p.x - sz.width / 2, y: p.y + 9, width: sz.width, height: sz.height), CGPoint(x: p.x, y: p.y + 9), .top),
            ]
            guard let hit = tries.first(where: { bounds.contains($0.0) && !taken.contains(where: $0.0.intersects) }) else { continue }
            taken.append(hit.0)
            drawHalo(text, size: landmarkSize, bold: true, at: hit.1, anchor: hit.2, in: ctx)
        }

        // Streets, major roads first, then the longest. A street can be named
        // in several places, but not twice close together.
        let streetSize: CGFloat = 9
        var drawn: [(name: String, at: CGPoint)] = []
        for s in m.streets where drawn.count < 60 {
            let p = v.toScreen(CGPoint(x: s.x, y: s.y))
            guard bounds.contains(p),
                  !drawn.contains(where: { $0.name == s.name && hypot($0.at.x - p.x, $0.at.y - p.y) < 220 }) else { continue }
            let text = s.name
            let resolved = ctx.resolve(label(text, size: streetSize, bold: false, Theme.ink))
            let sz = resolved.measure(in: CGSize(width: 400, height: 40))
            guard sz.width + 10 <= s.len * v.scale else { continue }
            let angle = Angle.degrees(s.a)
            let box = CGRect(x: -sz.width / 2, y: -sz.height / 2, width: sz.width, height: sz.height)
                .applying(CGAffineTransform(rotationAngle: angle.radians))
                .offsetBy(dx: p.x, dy: p.y)
            guard bounds.contains(box), !taken.contains(where: { $0.insetBy(dx: -3, dy: -3).intersects(box) }) else { continue }
            taken.append(box)
            drawn.append((s.name, p))
            var layer = ctx
            layer.translateBy(x: p.x, y: p.y)
            layer.rotate(by: angle)
            drawHalo(text, size: streetSize, bold: false, at: .zero, anchor: .center, in: layer)
        }
    }

    private func label(_ s: String, size: CGFloat, bold: Bool, _ color: Color) -> Text {
        Text(bold ? s.uppercased() : s).font(.custom(bold ? "Menlo-Bold" : "Menlo-Regular", size: size)).foregroundStyle(color)
    }

    /// A name with a paper halo around it, so it reads over the streets.
    private func drawHalo(_ s: String, size: CGFloat, bold: Bool, at p: CGPoint, anchor: UnitPoint, in ctx: GraphicsContext) {
        let halo = ctx.resolve(label(s, size: size, bold: bold, Theme.paper))
        let r: CGFloat = 1.4
        for (dx, dy) in [(-r, 0), (r, 0), (0, -r), (0, r), (-r, -r), (r, r), (-r, r), (r, -r)] {
            ctx.draw(halo, at: CGPoint(x: p.x + dx, y: p.y + dy), anchor: anchor)
        }
        ctx.draw(ctx.resolve(label(s, size: size, bold: bold, Theme.ink)), at: p, anchor: anchor)
    }

    /// The pin, drawn flat (the live map animates its own).
    func drawPin(at p: CGPoint, in ctx: GraphicsContext) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)), with: .color(Theme.red.opacity(0.28)))
        let dot = Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14))
        ctx.fill(dot, with: .color(Theme.red))
        ctx.stroke(dot, with: .color(Theme.paper), lineWidth: 2.5)
    }
}

/// Long names run off the map; keep the first few words.
private func short(_ n: String) -> String {
    guard n.count > 26 else { return n }
    let cut = String(n.prefix(25))
    return (cut.range(of: #"\s+\S*$"#, options: .regularExpression).map { String(cut[..<$0.lowerBound]) } ?? cut) + "…"
}

/// The red dot with a slow breathing halo.
struct Pin: View {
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
