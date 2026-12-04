import SwiftUI
import WidgetKit

@main
struct MomentsWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

/// Today's moment on the Home Screen and Lock Screen. Before the guess is
/// played it shows only the map with no names and the year ("Where is this?"),
/// so it never spoils the game; after, the moment itself. Turns over at midnight.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Provider()) { entry in
            WidgetBody(entry: entry)
                .containerBackground(Theme.paper, for: .widget)
        }
        .configurationDisplayName("Today’s moment")
        .description("The day’s guess, then the moment once you’ve played.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    /// Nil until the app has been opened once and written the feed.
    let day: WidgetFeed.Day?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, day: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let today = WidgetFeed.load()?.days.first { $0.date == Date.now.localDay }
        completion(Entry(date: .now, day: today ?? (context.isPreview ? .sample : nil)))
    }

    /// One entry per day the feed covers, each starting at local midnight.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let days = WidgetFeed.load()?.days ?? []
        let cal = Calendar.current
        var entries: [Entry] = []
        for d in days {
            let p = d.date.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3, let start = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { continue }
            if cal.isDateInToday(start) {
                entries.append(Entry(date: .now, day: d))
            } else if start > .now {
                entries.append(Entry(date: start, day: d))
            }
        }
        if entries.isEmpty { entries = [Entry(date: .now, day: nil)] }
        // After the last day, ask again (the app refreshes the feed whenever it opens).
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

/// Reads the size from the system and draws it (the drawing lives in Shared,
/// so the app can show every size while checking the design).
struct WidgetBody: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        TodayWidgetView(day: entry.day, family: family)
    }
}
