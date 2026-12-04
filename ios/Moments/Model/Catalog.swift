import SwiftUI
import CoreLocation

/// Everything the app shows, exported from the repo's data/ by
/// web/scripts/export-app.mjs. A copy is built in; a newer one is fetched
/// from the site when the app opens.
struct Catalog: Codable {
    let version: String
    let startDate: String
    let order: [String]
    let moments: [Moment]
    let links: [String: Links]
    let stills: [String: Still]
    let photos: [String: Photo]
    /// Map id → a fingerprint of the file; a new one means the saved copy is stale.
    let maps: [String: String]
}

extension Theme {
    static func color(for kind: Kind) -> Color { color(kind: kind.rawValue) }
}

enum Kind: String, Codable, CaseIterable, Identifiable {
    case film, sport, music
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

struct Location: Codable, Hashable {
    let city: String
    let country: String
    let region: String?
    let coordinates: [Double]

    /// "Hong Kong (Kowloon)" → "Hong Kong"
    var cityName: String {
        city.replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// "Clarksdale, USA", or just "West Africa" when there's no city.
    func label(_ sep: String = ", ") -> String {
        cityName.isEmpty ? country : "\(cityName)\(sep)\(country)"
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: coordinates[0], longitude: coordinates[1])
    }

    /// "51.507°N 0.128°W"
    var coordsLabel: String {
        func f(_ v: Double, _ pos: String, _ neg: String) -> String {
            String(format: "%.3f°%@", abs(v), v >= 0 ? pos : neg)
        }
        return "\(f(coordinates[0], "N", "S")) \(f(coordinates[1], "E", "W"))"
    }
}

struct Moment: Codable, Identifiable, Hashable {
    let id: String
    let kind: Kind
    let draft: Bool?
    let primaryLocation: Location
    let yearSet: Int?
    let yearReleased: Int?
    /// Sport and music: the day it happened, YYYY-MM-DD (sometimes only YYYY).
    let date: String?
    let locationThesis: String?
    let category: String
    let read: [String]?
    let readDraft: Bool?
    let film: Film?
    let event: Event?
    let pairsWith: Pair?

    struct Film: Codable {
        let title: String
        let director: String
        let runtimeMinutes: Int
        let language: String
        let aspectRatio: String
    }

    struct Event: Codable {
        let title: String
        let sport: String?
        let genre: String?
        let competition: String
        let venue: String
        let people: [String]
        let board: Board
        let dateLabel: String?
    }

    struct Board: Codable {
        let top: String
        let score: String
        let bottom: String
    }

    struct Pair: Codable {
        let id: String
        let note: String
    }

    static func == (a: Moment, b: Moment) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var title: String { film?.title ?? event?.title ?? "" }

    var year: Int {
        yearSet ?? yearReleased ?? Int(date?.prefix(4) ?? "") ?? 0
    }

    var place: Location { primaryLocation }

    /// Has a year and a thesis, so it can be in the rotation.
    var isComplete: Bool {
        yearSet != nil && !(locationThesis ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    }

    var categoryLabel: String {
        category == "hidden_gem" ? "Hidden gem" : "Cultural classic"
    }

    /// Film aspect ratio as a number: "2.39:1" → 2.39.
    var aspect: Double {
        guard let parts = film?.aspectRatio.split(separator: ":"), let w = Double(parts[0]) else { return 1.85 }
        let h = parts.count > 1 ? Double(parts[1]) ?? 1 : 1
        return w / h > 0 ? w / h : 1.85
    }

    /// The facts listed under the place.
    var fields: [(label: String, value: String)] {
        if let film {
            return [("Director", film.director), ("Language", film.language), ("Runtime", "\(film.runtimeMinutes) min")]
        }
        guard let event else { return [] }
        let day = date.map(formatDay) ?? ""
        if kind == .sport {
            return [("Sport", event.sport ?? ""), ("Event", event.competition), ("Venue", event.venue), ("Date", day)]
        }
        let released = event.dateLabel != nil
        return [
            ("Artist", event.people.joined(separator: ", ")),
            (released ? "Album" : "Event", event.competition),
            (released ? "Where" : "Venue", event.venue),
            (event.dateLabel ?? "Date", day),
        ]
    }
}

struct Links: Codable {
    let tmdb: Int?
    let imdb: String?
    let song: Song?
}

/// A song preview: from Apple (a fixed link) or Deezer (fetched fresh through our server).
struct Song: Codable {
    let title: String
    let artist: String
    let url: String
    let appleId: Int?
    let preview: String?
    let deezer: Int?
    let album: String?
    let art: String?
    let year: String?
}

struct Still: Codable {
    let width: Double
    let height: Double
    /// Where the crop is anchored, CSS style: "50% 30%".
    let focus: String
}

/// A Wikimedia Commons photo and the credit its licence asks for.
struct Photo: Codable {
    let caption: String
    let focus: String?
    let author: String
    let license: String
    let licenseUrl: String?
    let source: String
    let width: Double
    let height: Double
}

/// "50% 30%" → UnitPoint(x: 0.5, y: 0.3)
func focusPoint(_ css: String?) -> UnitPointValue {
    let parts = (css ?? "").split(separator: " ").compactMap { Double($0.replacingOccurrences(of: "%", with: "")) }
    return parts.count == 2 ? UnitPointValue(x: parts[0] / 100, y: parts[1] / 100) : UnitPointValue(x: 0.5, y: 0.5)
}

struct UnitPointValue {
    let x: Double
    let y: Double
}

/// "1936-08-03" → "3 Aug 1936". Some moments only know the year.
func formatDay(_ iso: String) -> String {
    let p = iso.split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return iso }
    let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    return "\(p[2]) \(months[p[1] - 1]) \(p[0])"
}
