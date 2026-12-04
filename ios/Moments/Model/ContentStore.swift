import Foundation
import Observation

/// Holds the content and answers "what's on today". Starts from the copy built
/// into the app (or a newer one saved earlier), then checks the site for a
/// newer export, so new moments and fixed reads arrive without an update.
@Observable
final class ContentStore {
    static let site = URL(string: "https://takeatrip.up.railway.app")!
    static let media = site.appending(path: "app")

    private(set) var content: Catalog
    private(set) var byId: [String: Moment] = [:]
    private(set) var schedule: [Moment] = []
    private var maps: [String: MapShapes] = [:]

    private static var savedURL: URL {
        URL.applicationSupportDirectory.appending(path: "content.json")
    }

    init() {
        let bundled = Self.decode(try? Data(contentsOf: Bundle.main.url(forResource: "content", withExtension: "json")!))!
        let saved = Self.decode(try? Data(contentsOf: Self.savedURL))
        content = saved.flatMap { $0.version > bundled.version ? $0 : nil } ?? bundled
        index()
    }

    private static func decode(_ data: Data?) -> Catalog? {
        guard let data else { return nil }
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return try? d.decode(Catalog.self, from: data)
    }

    private func index() {
        byId = Dictionary(uniqueKeysWithValues: content.moments.map { ($0.id, $0) })
        schedule = content.order.compactMap { byId[$0] }.filter(\.isComplete)
    }

    /// Fetches the latest content from the site and keeps it if it's newer.
    func refresh() async {
        guard let (data, _) = try? await URLSession.shared.data(from: Self.media.appending(path: "content.json")),
              let fresh = Self.decode(data), fresh.version > content.version
        else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: Self.savedURL)
        content = fresh
        index()
    }

    // MARK: Today

    /// Whole days between the rotation's start and the viewer's local today, as on the web.
    func daysSinceStart(_ date: Date = .now) -> Int {
        let p = content.startDate.split(separator: "-").compactMap { Int($0) }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let start = utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))!
        let local = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let today = utc.date(from: local)!
        return utc.dateComponents([.day], from: start, to: today).day ?? 0
    }

    /// "Moments #16"
    func dayNumber(_ date: Date = .now) -> Int { daysSinceStart(date) + 1 }

    /// The same pick for everyone on the same date; offset steps through with Another.
    func dayPick(_ list: [Moment], _ date: Date = .now, offset: Int = 0) -> Moment? {
        guard !list.isEmpty else { return nil }
        let n = list.count
        return list[(((daysSinceStart(date) + offset) % n) + n) % n]
    }

    func list(_ kind: Kind) -> [Moment] { schedule.filter { $0.kind == kind } }

    func todaysMoment(_ date: Date = .now) -> Moment? { dayPick(schedule, date) }

    // MARK: Media

    func stillURL(_ id: String) -> URL? {
        content.stills[id] == nil ? nil : Self.media.appending(path: "stills/\(id).webp")
    }

    func photoURL(_ id: String) -> URL? {
        content.photos[id] == nil ? nil : Self.media.appending(path: "photos/\(id).webp")
    }

    /// A moment's city map: from memory, then the disk cache, then the site.
    func map(_ id: String) async -> MapShapes? {
        if let m = maps[id] { return m }
        guard let version = content.maps[id] else { return nil }
        let cached = URL.cachesDirectory.appending(path: "maps/\(id)-\(version).json")
        var data = await Task.detached { try? Data(contentsOf: cached) }.value
        if data == nil, let (fetched, response) = try? await URLSession.shared.data(from: Self.media.appending(path: "maps/\(id).json")),
           (response as? HTTPURLResponse)?.statusCode == 200 {
            try? FileManager.default.createDirectory(at: cached.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fetched.write(to: cached)
            data = fetched
        }
        guard let data else { return nil }
        let parsed = await Task.detached(priority: .userInitiated) { () -> MapShapes? in
            guard let raw = try? JSONDecoder().decode(MapData.self, from: data) else { return nil }
            return MapShapes(raw)
        }.value
        guard let shapes = parsed else { return nil }
        if let m = maps[id] { return m } // another view finished it first
        maps[id] = shapes
        return shapes
    }
}
