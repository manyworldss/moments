import SwiftUI

/// The world map: every moment as a pin on the dotted world, drawn by us (as
/// on the web), not Apple Maps. Drag to pan, pinch to zoom, tap a pin or a
/// card to pick a moment, then open it.
struct WorldMapView: View {
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path: [Route] = []
    @State private var filter: Kind?
    @State private var selected: String?
    /// Moments in the same place (too close to split even fully zoomed in).
    @State private var place: [String]?
    @State private var view: WorldView?
    @State private var gestureStart: WorldView?
    @State private var size: CGSize = .zero
    @State private var picked = 0

    private var pins: [WorldPin] {
        store.schedule
            .filter { filter == nil || $0.kind == filter }
            .map { WorldPin(m: $0, p: World.shared.toMap($0.place.coordinates)) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 12) {
                filters
                GeometryReader { g in
                    ZStack(alignment: .bottomLeading) {
                        if let view {
                            WorldCanvas(
                                cx: view.cx, cy: view.cy, logU: log(view.u),
                                pins: pins, selected: selected, stamps: passport.stamps,
                                placeName: store.placeName
                            )
                        }
                        readout
                    }
                    .frame(width: g.size.width, height: g.size.height)
                    .background(Theme.paper)
                    .clipShape(.rect)
                    .contentShape(.rect)
                    .gesture(panZoom.simultaneously(with: SpatialTapGesture().onEnded { tap($0.location) }))
                    .overlay(alignment: .topTrailing) { zoomButtons }
                    .onAppear { setSize(g.size) }
                    .onChange(of: g.size) { _, s in setSize(s) }
                }
                .overlay(Rectangle().strokeBorder(Theme.line, lineWidth: 1))
                .padding(.horizontal, Theme.gutter)
                tray
            }
            .padding(.bottom, 12)
            .paper()
            .navigationTitle("The world map")
            .navigationBarTitleDisplayMode(.inline)
            .routes($path)
            .sensoryFeedback(.selection, trigger: picked)
        }
    }

    // MARK: View state

    private func setSize(_ s: CGSize) {
        guard s.width > 1, s.height > 1 else { return }
        size = s
        if let v = view {
            view = v.clamped(to: s)
        } else if let today = store.todaysMoment() {
            let p = World.shared.toMap(today.place.coordinates)
            view = WorldView(cx: p.x, cy: p.y, u: WorldView.maxU(s)).clamped(to: s)
        }
    }

    private func fly(to target: WorldView) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.65)) { view = target.clamped(to: size) }
    }

    private var panZoom: some Gesture {
        SimultaneousGesture(DragGesture(minimumDistance: 6), MagnifyGesture())
            .onChanged { value in
                guard let v = view else { return }
                let start = gestureStart ?? v
                if gestureStart == nil { gestureStart = v }
                let scale = value.second?.magnification ?? 1
                let u = start.u / scale
                let t = value.first?.translation ?? .zero
                // Zoom about the pinch point, and move with the fingers.
                var next = start
                next.u = min(WorldView.maxU(size), max(WorldView.minU, u))
                if let anchor = value.second?.startLocation {
                    let wx = start.cx + (anchor.x - size.width / 2) * start.u
                    let wy = start.cy + (anchor.y - size.height / 2) * start.u
                    next.cx = wx - (anchor.x - size.width / 2) * next.u
                    next.cy = wy - (anchor.y - size.height / 2) * next.u
                }
                next.cx -= t.width * next.u
                next.cy -= t.height * next.u
                view = next.clamped(to: size)
            }
            .onEnded { _ in gestureStart = nil }
    }

    /// A tap: pick the nearest pin within a finger's reach, or clear.
    private func tap(_ point: CGPoint) {
        guard let v = view else { return }
        let wx = v.cx + (point.x - size.width / 2) * v.u
        let wy = v.cy + (point.y - size.height / 2) * v.u
        let groups = groupPins(pins, u: v.u)
        guard let hit = groups.map({ ($0, hypot($0.x - wx, $0.y - wy) / v.u) }).filter({ $0.1 < 26 }).min(by: { $0.1 < $1.1 })?.0 else {
            withAnimation(.smooth) {
                selected = nil
                place = nil
            }
            return
        }
        picked += 1
        if hit.items.count == 1 {
            withAnimation(.smooth) { selected = hit.items[0].m.id }
            return
        }
        let gap = nearestGap(hit.items)
        if gap / WorldView.minU < mergePx {
            // Same place, e.g. two London moments: list them in the tray.
            withAnimation(.smooth) {
                place = hit.items.map(\.m.id)
                selected = hit.items[0].m.id
            }
            fly(to: WorldView(cx: hit.x, cy: hit.y, u: min(v.u, 0.12)))
        } else {
            // Close but separate places: zoom in until they split.
            fly(to: WorldView(cx: hit.x, cy: hit.y, u: max(WorldView.minU, gap / (mergePx * 1.6))))
        }
    }

    private func pick(_ p: WorldPin) {
        picked += 1
        withAnimation(.smooth) { selected = p.m.id }
        let others = pins.filter { $0.m.id != p.m.id }.map { hypot($0.p.x - p.p.x, $0.p.y - p.p.y) }.filter { $0 / WorldView.minU >= mergePx }
        let fit = others.min().map { $0 / (mergePx * 1.6) } ?? 0.12
        fly(to: WorldView(cx: p.p.x, cy: p.p.y, u: max(WorldView.minU, min(view?.u ?? 0.12, 0.12, fit))))
    }

    // MARK: Controls

    private var filters: some View {
        HStack(spacing: 8) {
            ForEach([nil] + Kind.allCases.map(Optional.some), id: \.self) { k in
                let on = filter == k
                Button {
                    withAnimation(.smooth) { filter = k }
                } label: {
                    Text((k?.label ?? "All").uppercased())
                        .font(.mono(11, bold: true))
                        .tracking(1.5)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .foregroundStyle(on ? Theme.paper : k.map(Theme.color(for:)) ?? Theme.ink)
                        .background(on ? (k.map(Theme.color(for:)) ?? Theme.ink) : .clear, in: .capsule)
                        .overlay(Capsule().strokeBorder(k.map(Theme.color(for:)) ?? Theme.ink, lineWidth: 1.2))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.top, 8)
    }

    private var zoomButtons: some View {
        VStack(spacing: 8) {
            ForEach([("plus", 0.6), ("minus", 1 / 0.6)], id: \.0) { icon, factor in
                Button {
                    if let v = view { fly(to: WorldView(cx: v.cx, cy: v.cy, u: v.u * factor)) }
                } label: {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.glass)
                .accessibilityLabel(icon == "plus" ? "Zoom in" : "Zoom out")
            }
        }
        .padding(10)
    }

    @ViewBuilder private var readout: some View {
        if let v = view {
            let lat = World.shared.north - v.cy * World.shared.step
            let lon = v.cx * World.shared.step - 180
            Text(String(format: "%.1f°%@ %.1f°%@", abs(lat), lat >= 0 ? "N" : "S", abs(lon), lon >= 0 ? "E" : "W"))
                .font(.mono(10))
                .foregroundStyle(Theme.inkMute)
                .padding(10)
                .accessibilityHidden(true)
        }
    }

    private var tray: some View {
        let inTray = place.map { ids in pins.filter { ids.contains($0.m.id) } } ?? pins
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    if let place, let first = inTray.first {
                        Button {
                            withAnimation(.smooth) { self.place = nil }
                        } label: {
                            card(kind: store.placeName(first.m), title: "\(place.count) moments here", sub: "Show all →", on: false, dashed: true)
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(inTray, id: \.m.id) { p in
                        let on = p.m.id == selected
                        VStack(alignment: .leading, spacing: 0) {
                            Button { pick(p) } label: {
                                card(
                                    kind: p.m.kind.label + (passport.stamps[p.m.id] != nil ? " · Stamped" : ""),
                                    title: p.m.title,
                                    sub: "\(store.placeName(p.m)) / \(String(p.m.year))",
                                    on: on,
                                    color: Theme.color(for: p.m.kind)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if on {
                                NavigationLink(value: Route.moment(p.m.id)) {
                                    Text("Open →")
                                        .font(.mono(12, bold: true))
                                        .padding(.horizontal, 12)
                                        .frame(height: 30)
                                        .foregroundStyle(Theme.paper)
                                        .background(Theme.red, in: .capsule)
                                }
                                .buttonStyle(.plain)
                                .padding(10)
                                .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .id(p.m.id)
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
            .onChange(of: selected) { _, id in
                guard let id else { return }
                withAnimation(.smooth) { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .frame(height: 118)
    }

    private func card(kind: String, title: String, sub: String, on: Bool, color: Color = Theme.ink, dashed: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(kind, color: color)
            Text(title).font(.mono(14, bold: true)).lineLimit(2).multilineTextAlignment(.leading)
            Text(sub).font(.mono(11)).foregroundStyle(Theme.inkMute).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(width: 210, height: 118, alignment: .topLeading)
        .background(on ? Theme.paperRaised : .clear, in: .rect(cornerRadius: 4))
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(on ? Theme.ink : Theme.line, style: StrokeStyle(lineWidth: on ? 1.5 : 1, dash: dashed ? [4, 3] : []))
        )
    }
}

// MARK: - The world itself

/// The dotted world from web/src/world.json (Natural Earth), one dot per 2°.
struct World {
    let step: Double
    let north: Double
    let cols: Double
    let rows: Double
    let dots: Path

    static let shared: World = {
        struct Raw: Decodable { let step, north, cols, rows: Double; let dots: String }
        let url = Bundle.main.url(forResource: "world", withExtension: "json")!
        let raw = try! JSONDecoder().decode(Raw.self, from: Data(contentsOf: url))
        // Each dot is written "Mx yh.4v.4h-.4z": a 0.4 square at x, y.
        var path = Path()
        let re = try! NSRegularExpression(pattern: #"M(-?[\d.]+)[ ,](-?[\d.]+)"#)
        let s = raw.dots as NSString
        for match in re.matches(in: raw.dots, range: NSRange(location: 0, length: s.length)) {
            let x = Double(s.substring(with: match.range(at: 1)))!
            let y = Double(s.substring(with: match.range(at: 2)))!
            path.addEllipse(in: CGRect(x: x, y: y, width: 0.4, height: 0.4))
        }
        return World(step: raw.step, north: raw.north, cols: raw.cols, rows: raw.rows, dots: path)
    }()

    func toMap(_ c: [Double]) -> CGPoint {
        CGPoint(x: (c[1] + 180) / step, y: (north - c[0]) / step)
    }
}

/// Where the map is looking: centre in map units, and map units per point.
struct WorldView: Equatable {
    var cx: CGFloat
    var cy: CGFloat
    var u: CGFloat

    /// Most zoomed in: a 2° dot is about 11 points.
    static let minU: CGFloat = 0.035

    /// Most zoomed out: the world just covers the frame.
    static func maxU(_ s: CGSize) -> CGFloat {
        min(World.shared.cols / s.width, World.shared.rows / s.height)
    }

    func clamped(to s: CGSize) -> WorldView {
        let u = min(Self.maxU(s), max(Self.minU, self.u))
        let hw = s.width * u / 2, hh = s.height * u / 2
        return WorldView(
            cx: min(World.shared.cols - hw, max(hw, cx)),
            cy: min(World.shared.rows - hh, max(hh, cy)),
            u: u
        )
    }
}

struct WorldPin {
    let m: Moment
    let p: CGPoint
}

struct PinGroup {
    var x: CGFloat
    var y: CGFloat
    var items: [WorldPin]
}

/// Pins closer than this many points are drawn as one numbered marker.
private let mergePx: CGFloat = 36

/// Merge pins that would overlap at this zoom; they split apart as you zoom in.
func groupPins(_ list: [WorldPin], u: CGFloat) -> [PinGroup] {
    var groups: [PinGroup] = []
    for p in list {
        if let i = groups.firstIndex(where: { hypot($0.x - p.p.x, $0.y - p.p.y) / u < mergePx }) {
            groups[i].items.append(p)
            groups[i].x = groups[i].items.map(\.p.x).reduce(0, +) / CGFloat(groups[i].items.count)
            groups[i].y = groups[i].items.map(\.p.y).reduce(0, +) / CGFloat(groups[i].items.count)
        } else {
            groups.append(PinGroup(x: p.p.x, y: p.p.y, items: [p]))
        }
    }
    return groups
}

/// The closest two pins in a group, in map units.
private func nearestGap(_ items: [WorldPin]) -> CGFloat {
    var d = CGFloat.infinity
    for i in items.indices {
        for j in items.indices where j > i {
            d = min(d, hypot(items[i].p.x - items[j].p.x, items[i].p.y - items[j].p.y))
        }
    }
    return d
}

/// The drawing. Animatable, so flying to a pin glides smoothly.
private struct WorldCanvas: View, Animatable {
    var cx: CGFloat
    var cy: CGFloat
    var logU: CGFloat
    let pins: [WorldPin]
    let selected: String?
    let stamps: [String: String]
    let placeName: (Moment) -> String

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(cx, cy), logU) }
        set {
            cx = newValue.first.first
            cy = newValue.first.second
            logU = newValue.second
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let u = exp(logU)
            let ox = cx - size.width * u / 2, oy = cy - size.height * u / 2
            let screen = { (p: CGPoint) in CGPoint(x: (p.x - ox) / u, y: (p.y - oy) / u) }
            let w = World.shared

            // Meridians every 30°, and a few parallels; the equator dashed red.
            var grid = Path()
            for i in 0...12 {
                let x = (CGFloat(i) * 15 - ox) / u
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for lat in [75.0, 60, 45, 30, 15, -15, -30, -45] {
                let y = ((w.north - lat) / w.step - oy) / u
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            ctx.stroke(grid, with: .color(Theme.line), lineWidth: 1)
            let eq = (w.north / w.step - oy) / u
            ctx.stroke(Path { $0.move(to: CGPoint(x: 0, y: eq)); $0.addLine(to: CGPoint(x: size.width, y: eq)) },
                       with: .color(Theme.red.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

            var land = ctx
            land.translateBy(x: -ox / u, y: -oy / u)
            land.scaleBy(x: 1 / u, y: 1 / u)
            land.fill(w.dots, with: .color(Theme.ink.opacity(0.26)))

            let groups = groupPins(pins, u: u)
            let labelled = pickLabels(groups, u: u)
            let close = u < 0.16
            for g in groups {
                let c = screen(CGPoint(x: g.x, y: g.y))
                let on = g.items.contains { $0.m.id == selected }
                if on {
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 17, y: c.y - 17, width: 34, height: 34)), with: .color(Theme.red.opacity(0.22)))
                }
                var label: String?
                if g.items.count > 1 {
                    let r: CGFloat = 10
                    let dot = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                    ctx.fill(dot, with: .color(Theme.ink))
                    ctx.stroke(dot, with: .color(Theme.paper), lineWidth: 2)
                    ctx.draw(Text("\(g.items.count)").font(.custom("Menlo-Bold", size: 10)).foregroundStyle(Theme.paper), at: c)
                    let names = Array(NSOrderedSet(array: g.items.map { placeName($0.m).uppercased() })) as! [String]
                    label = names.count == 1 ? "\(names[0]) · \(g.items.count) MOMENTS" : names.joined(separator: " / ")
                } else {
                    let p = g.items[0]
                    let r: CGFloat = on ? 7 : 5
                    let fill = stamps[p.m.id] != nil && !on ? Theme.ink : Theme.color(for: p.m.kind)
                    let shape: Path = switch p.m.kind {
                    case .film: Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                    case .sport: Path(CGRect(x: -r * 0.9, y: -r * 0.9, width: r * 1.8, height: r * 1.8))
                        .applying(CGAffineTransform(rotationAngle: .pi / 4))
                        .applying(CGAffineTransform(translationX: c.x, y: c.y))
                    case .music: Path(roundedRect: CGRect(x: c.x - r * 0.9, y: c.y - r * 0.9, width: r * 1.8, height: r * 1.8), cornerRadius: r * 0.35)
                    }
                    ctx.fill(shape, with: .color(fill))
                    ctx.stroke(shape, with: .color(Theme.paper), lineWidth: 2)
                    label = "\(placeName(p.m).uppercased()) \(String(p.m.year))"
                }
                if let label, (close || on), labelled.contains(where: { $0.x == g.x && $0.y == g.y }) {
                    let at = CGPoint(x: c.x + (g.items.count > 1 ? 14 : 11), y: c.y)
                    let t = Text(label).font(.custom("Menlo-Bold", size: 11)).tracking(0.9)
                    let halo = ctx.resolve(t.foregroundStyle(Theme.paper))
                    for (dx, dy) in [(-1.5, 0.0), (1.5, 0), (0, -1.5), (0, 1.5)] {
                        ctx.draw(halo, at: CGPoint(x: at.x + dx, y: at.y + dy), anchor: .leading)
                    }
                    ctx.draw(ctx.resolve(t.foregroundStyle(Theme.ink)), at: at, anchor: .leading)
                }
            }
        }
        .accessibilityLabel("World map with \(pins.count) moments")
    }

    /// Labels run right from each pin. Drop any that would overlap one already
    /// placed; the picked pin's label goes first.
    private func pickLabels(_ groups: [PinGroup], u: CGFloat) -> [PinGroup] {
        func chars(_ g: PinGroup) -> Int {
            g.items.count > 1
                ? Set(g.items.map { placeName($0.m) }).joined(separator: " / ").count + 4
                : "\(placeName(g.items[0].m)) \(g.items[0].m.year)".count
        }
        let sorted = groups.sorted { a, b in
            a.items.contains { $0.m.id == selected } && !b.items.contains { $0.m.id == selected }
        }
        var placed: [CGRect] = []
        var keep: [PinGroup] = []
        for g in sorted {
            let box = CGRect(x: g.x / u - 8, y: g.y / u - 10, width: 22 + CGFloat(chars(g)) * 7.5, height: 18)
            if placed.contains(where: { $0.intersects(box) }) { continue }
            placed.append(box)
            keep.append(g)
        }
        return keep
    }
}
