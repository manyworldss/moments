import SwiftUI

/// One city map as built by web/scripts/build-maps.mjs: SVG path strings in a
/// 600 × 420 frame, from OpenStreetMap data.
nonisolated struct MapData: Decodable, Sendable {
    let width: Double
    let height: Double
    let base: String
    let sea: String
    let land: String
    let water: String
    let major: String
    let minor: String
    let rail: String
    let dot: [Double]
    let attribution: String
    let parks: String?
    let stadiums: String?
    let landmarks: [Landmark]?
    let wide: Wide?

    struct Landmark: Decodable, Hashable, Sendable {
        let x: Double
        let y: Double
        let name: String
    }

    /// The zoomed-out view around the place, for the guess's last clue.
    struct Wide: Decodable, Sendable {
        let zoom: Double
        let base: String
        let sea: String
        let land: String
        let water: String
        let roads: String
        let rivers: String
        let places: [Landmark]
        let dot: [Double]
    }
}

/// The same map with its paths parsed once, ready to draw. Parsed off the
/// main thread (a big city is over half a megabyte of path text).
nonisolated struct MapShapes: Sendable {
    let size: CGSize
    let landBase: Bool
    let sea, land, water, major, minor, rail, parks, stadiums: Path
    let dot: CGPoint
    let landmarks: [MapData.Landmark]
    let attribution: String
    let wide: WideShapes?

    struct WideShapes: Sendable {
        let zoom: CGFloat
        let landBase: Bool
        let sea, land, water, roads, rivers: Path
        let places: [MapData.Landmark]
        let dot: CGPoint
    }

    init(_ m: MapData) {
        size = CGSize(width: m.width, height: m.height)
        landBase = m.base == "land"
        sea = SVGPath.parse(m.sea)
        land = SVGPath.parse(m.land)
        water = SVGPath.parse(m.water)
        major = SVGPath.parse(m.major)
        minor = SVGPath.parse(m.minor)
        rail = SVGPath.parse(m.rail)
        parks = SVGPath.parse(m.parks ?? "")
        stadiums = SVGPath.parse(m.stadiums ?? "")
        dot = CGPoint(x: m.dot[0], y: m.dot[1])
        landmarks = m.landmarks ?? []
        attribution = m.attribution
        wide = m.wide.map { w in
            WideShapes(
                zoom: w.zoom,
                landBase: w.base == "land",
                sea: SVGPath.parse(w.sea),
                land: SVGPath.parse(w.land),
                water: SVGPath.parse(w.water),
                roads: SVGPath.parse(w.roads),
                rivers: SVGPath.parse(w.rivers),
                places: w.places,
                dot: CGPoint(x: w.dot[0], y: w.dot[1])
            )
        }
    }
}

/// Reads the small SVG path subset the map builder writes: M, L and Z with
/// absolute coordinates.
nonisolated enum SVGPath {
    static func parse(_ d: String) -> Path {
        var path = Path()
        var moving = true
        var pendingX: CGFloat?
        var numStart: Int?
        let b = Array(d.utf8)

        func push(_ v: CGFloat) {
            guard let x = pendingX else {
                pendingX = v
                return
            }
            let p = CGPoint(x: x, y: v)
            if moving {
                path.move(to: p)
                moving = false // further pairs after M are lines
            } else {
                path.addLine(to: p)
            }
            pendingX = nil
        }

        func endNumber(_ end: Int) {
            if let s = numStart, s < end, let v = Double(String(decoding: b[s..<end], as: UTF8.self)) {
                push(CGFloat(v))
            }
            numStart = nil
        }

        for i in 0..<b.count {
            switch b[i] {
            case 48...57, 46: // 0-9 .
                if numStart == nil { numStart = i }
            case 45: // -
                endNumber(i)
                numStart = i
            case 77, 109: // M m
                endNumber(i)
                moving = true
                pendingX = nil
            case 76, 108: // L l
                endNumber(i)
                moving = false
                pendingX = nil
            case 90, 122: // Z z
                endNumber(i)
                path.closeSubpath()
                pendingX = nil
            default: // space or comma
                endNumber(i)
            }
        }
        endNumber(b.count)
        return path
    }
}
