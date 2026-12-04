import Foundation

/// The parts of the day that must match the web exactly, so a friend on the
/// web and you on the phone get the same guess on the same day.
extension ContentStore {
    /// "Hong Kong", or the country when there's no city. What the guess asks for.
    func placeName(_ m: Moment) -> String {
        m.place.cityName.isEmpty ? m.place.country : m.place.cityName
    }

    /// Six places to choose from, one of them right, the same for everyone today.
    /// A port of guessOptions in web/src/extras.ts, same seed and shuffle.
    func guessOptions(_ answer: Moment, _ date: Date = .now) -> [String] {
        var rnd = Seeded(seed: daysSinceStart(date) * 7919 + 17)
        let right = placeName(answer)
        var seen = Set<String>()
        var pool = schedule.map(placeName).filter { seen.insert($0).inserted && $0 != right }
        for i in stride(from: pool.count - 1, to: 0, by: -1) {
            pool.swapAt(i, Int(rnd.next() * Double(i + 1)))
        }
        var options = [right] + pool.prefix(5)
        for i in stride(from: options.count - 1, to: 0, by: -1) {
            options.swapAt(i, Int(rnd.next() * Double(i + 1)))
        }
        return options
    }

    /// Sport and music moments whose date falls on today's month and day.
    func onThisDay(_ date: Date = .now) -> [Moment] {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        let md = String(format: "%02d-%02d", c.month!, c.day!)
        return schedule.filter { $0.kind != .film && ($0.date?.count ?? 0) == 10 && $0.date!.suffix(5) == md }
    }

    /// Up to n moments within ten years, nearest first.
    func aroundTheSameTime(_ m: Moment, n: Int = 2) -> [(Moment, String)] {
        var near: [(m: Moment, d: Int)] = []
        for o in schedule where o.id != m.id {
            let d = o.year - m.year
            if abs(d) <= 10 { near.append((o, d)) }
        }
        near.sort { a, b in abs(a.d) != abs(b.d) ? abs(a.d) < abs(b.d) : a.d < b.d }
        return near.prefix(n).map { o, d in
            if d == 0 { return (o, "Same year") }
            let unit = abs(d) == 1 ? "year" : "years"
            return (o, "\(abs(d)) \(unit) \(d > 0 ? "later" : "earlier")")
        }
    }

    /// Up to n moments within 1,500 km, nearest first.
    func nearby(_ m: Moment, n: Int = 2) -> [(Moment, String)] {
        var near: [(m: Moment, d: Double)] = []
        for o in schedule where o.id != m.id {
            let d = km(m.place.coordinates, o.place.coordinates)
            if d <= 1500 { near.append((o, d)) }
        }
        near.sort { $0.d < $1.d }
        return near.prefix(n).map { o, d in
            if o.place.cityName == m.place.cityName { return (o, "Same city") }
            if d < 1000 { return (o, "\(Int((d / 10).rounded()) * 10) km away") }
            let hundreds = Int((d / 100).rounded()) * 100
            return (o, "\(hundreds.formatted()) km away")
        }
    }

    private func km(_ a: [Double], _ b: [Double]) -> Double {
        let r = Double.pi / 180
        let h = pow(sin((b[0] - a[0]) * r / 2), 2) + cos(a[0] * r) * cos(b[0] * r) * pow(sin((b[1] - a[1]) * r / 2), 2)
        return 12742 * asin(sqrt(h))
    }

    /// The text people share: no spoilers, just how it went.
    func shareText(day: Int, _ rec: GuessRecord) -> String {
        "Moments #\(day) \(rec.squares.joined()) \(rec.solved ? "got it in \(rec.tries.count)" : "didn’t get it")\n\(Self.site.absoluteString)"
    }
}

/// The web's small seeded random (a 32-bit LCG), so options match across apps.
struct Seeded {
    private var s: UInt64

    init(seed: Int) {
        let v = UInt64(UInt32(truncatingIfNeeded: seed))
        s = v == 0 ? 1 : v
    }

    mutating func next() -> Double {
        s = (s &* 1_664_525 &+ 1_013_904_223) & 0xFFFF_FFFF
        return Double(s) / 4_294_967_296
    }
}

struct GuessRecord: Codable, Equatable {
    var id: String
    var tries: [String]
    var solved: Bool

    static let maxTries = 3
    var over: Bool { solved || tries.count >= Self.maxTries }

    /// ⬛ for a miss, 🟥 for the right one.
    var squares: [String] {
        tries.indices.map { solved && $0 == tries.count - 1 ? "🟥" : "⬛" }
    }
}
