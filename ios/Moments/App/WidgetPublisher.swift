import SwiftUI
import WidgetKit

/// Keeps the widget's feed up to date: the next week's moments, whether
/// today's has been visited, and a picture of each map (drawn here, since the
/// widget can't load or draw maps itself).
enum WidgetPublisher {
    static let daysAhead = 7

    static func publish(store: ContentStore, passport: Passport) async {
        guard let folder = WidgetFeed.folder else { return }
        try? FileManager.default.createDirectory(at: folder.appending(path: "maps"), withIntermediateDirectories: true)

        var days: [WidgetFeed.Day] = []
        for offset in 0..<daysAhead {
            guard let date = Calendar.current.date(byAdding: .day, value: offset, to: .now),
                  let m = store.todaysMoment(date) else { continue }
            let number = store.dayNumber(date)
            let shapes = await store.map(m.id)
            days.append(WidgetFeed.Day(
                date: date.localDay, number: number, id: m.id, title: m.title,
                place: store.placeName(m), country: m.place.country, year: m.year, kind: m.kind.rawValue,
                visited: passport.stamps[m.id] != nil,
                pin: shapes.map { [$0.dot.x / $0.size.width, $0.dot.y / $0.size.height] }
            ))
            await drawMap(m.id, store: store)
        }
        WidgetFeed(days: days).save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Draws a moment's map to a picture once for each mode.
    private static func drawMap(_ id: String, store: ContentStore) async {
        for light in [false, true] {
            guard let url = WidgetFeed.mapURL(id, light: light), !FileManager.default.fileExists(atPath: url.path()),
                  let shapes = await store.map(id) else { continue }
            let renderer = ImageRenderer(content: MapSnapshot(shapes: shapes)
                .frame(width: 360, height: 252)
                .environment(\.colorScheme, light ? .light : .dark))
            renderer.scale = 2
            try? renderer.uiImage?.pngData()?.write(to: url, options: .atomic)
        }
    }
}

/// A still city map, drawn in one go (no loading, no animation).
struct MapSnapshot: View {
    let shapes: MapShapes

    var body: some View {
        Canvas { ctx, size in
            var c = ctx
            let s = size.width / shapes.size.width
            c.scaleBy(x: s, y: s)
            let painter = MapPainter(markers: true)
            painter.drawClose(shapes, in: &c)
            painter.drawPin(at: shapes.dot, in: c)
        }
        .background(Theme.paperRaised)
    }
}
