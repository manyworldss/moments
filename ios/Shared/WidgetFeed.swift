import Foundation

/// What the app hands the widget, through the shared app group: the moment
/// for each of the next few days, whether today's guess is played, and a
/// picture of each map. The widget never fetches or works anything out itself.
struct WidgetFeed: Codable {
    var days: [Day]

    struct Day: Codable, Hashable {
        /// The phone's local date, YYYY-MM-DD.
        let date: String
        /// "Moments #8"
        let number: Int
        let id: String
        let title: String
        /// "Hiroshima", or the country when there's no city.
        let place: String
        let country: String
        let year: Int
        /// "film", "sport" or "music"
        let kind: String
        /// The guess is done (solved or out of tries), so the moment can be shown.
        var played: Bool
        var solved: Bool
        var tries: Int
        /// Where the pin sits in the map picture, 0–1 across and down, so a small
        /// widget can crop around it.
        var pin: [Double]?
    }

    static let group = "group.com.manyworldss.takeatrip"
    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    static var fileURL: URL? { folder?.appending(path: "widget.json") }

    /// The map picture for a moment, in light or dark: unnamed landmarks, so it
    /// never gives the guess away.
    static func mapURL(_ id: String, light: Bool = false) -> URL? {
        folder?.appending(path: "maps/\(id)-\(light ? "light" : "dark").png")
    }

    static func load() -> WidgetFeed? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetFeed.self, from: data)
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// The deep links the widget opens.
    static func link(for day: Day) -> URL {
        URL(string: day.played ? "takeatrip://moment/\(day.id)" : "takeatrip://guess")!
    }
}

extension Date {
    /// This date on the phone's own calendar, YYYY-MM-DD.
    var localDay: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}

extension WidgetFeed.Day {
    static let sample = WidgetFeed.Day(
        date: Date.now.localDay, number: 8, id: "", title: "Drive My Car", place: "Hiroshima", country: "Japan",
        year: 2021, kind: "film", played: false, solved: false, tries: 0, pin: nil
    )
}
