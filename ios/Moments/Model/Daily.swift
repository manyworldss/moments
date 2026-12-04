import Foundation

/// Moments related by day, time and place.
extension ContentStore {
    /// "Hong Kong", or the country when there's no city.
    func placeName(_ m: Moment) -> String {
        m.place.cityName.isEmpty ? m.place.country : m.place.cityName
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
}
