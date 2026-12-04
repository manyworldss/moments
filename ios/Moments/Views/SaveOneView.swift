import SwiftUI

/// Save one: six well-known films from one year (or one kind of film in one
/// decade). Keep one; the rest go. Or pick the highest rated. The fun is the
/// rush of memories from seeing them together.
struct SaveOneView: View {
    @State private var mode: SaveOneMode? = {
        #if DEBUG
        // -saveYear 1994 starts a round straight away (for checking in the simulator).
        let y = UserDefaults.standard.integer(forKey: "saveYear")
        if y > 0 { return SaveOneMode(by: .year(y), game: .save) }
        #endif
        return nil
    }()

    var body: some View {
        Group {
            if let films = SaveOneFilm.all {
                if let current = mode {
                    // Never force-unwrap here: SwiftUI can redraw this once more
                    // after "Change" clears the mode, which would crash.
                    SaveOnePlay(all: films, mode: Binding(get: { mode ?? current }, set: { mode = $0 }))
                } else {
                    SaveOneStart { mode = $0 }
                }
            }
        }
        .paper()
        .navigationTitle(mode?.game == .rate ? "Highest rated" : "Save one")
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        // Autoplay ends by pressing "Change", then starts again (the crash path).
        .onReceive(NotificationCenter.default.publisher(for: .init("autoplayChange"))) { _ in
            withAnimation(.smooth) { mode = nil }
            Task {
                try? await Task.sleep(for: .seconds(1))
                mode = SaveOneMode(by: .year(1999), game: .save)
                try? await Task.sleep(for: .seconds(1))
                withAnimation(.smooth) { mode = nil }
                print("AUTOPLAY change done")
            }
        }
        #endif
        .toolbar {
            if mode != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Change") { withAnimation(.smooth) { mode = nil } }
                        .font(.mono(13, bold: true))
                }
            }
        }
    }
}

struct SaveOneFilm: Decodable, Identifiable, Hashable {
    let id: Int
    let t: String
    let y: Int
    let g: [Int]
    let p: String
    let r: Double
    let v: Int

    var poster: URL? { URL(string: "https://image.tmdb.org/t/p/w342\(p)") }

    /// The bundled film list (from web/src/saveone.json), most voted first within each year.
    static let all: [SaveOneFilm]? = {
        guard let url = Bundle.main.url(forResource: "saveone", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([SaveOneFilm].self, from: data)
    }()

    /// A film's place in its year's list (0 = most voted).
    static let rank: [Int: Int] = {
        var out: [Int: Int] = [:]
        var prev: SaveOneFilm?
        for f in all ?? [] {
            out[f.id] = prev?.y == f.y ? (out[prev!.id] ?? 0) + 1 : 0
            prev = f
        }
        return out
    }()
}

enum SaveOneGame { case save, rate }

struct SaveOneMode: Equatable {
    enum By: Equatable {
        case year(Int)
        case genre(Int, decade: Int)
    }
    var by: By
    var game: SaveOneGame
}

private let firstYear = 1970
private let lastYear = Calendar.current.component(.year, from: .now) - 1
private let genres: [(id: Int, name: String)] = [
    (35, "Comedy"), (27, "Horror"), (878, "Sci-fi"), (16, "Animation"), (28, "Action"),
    (10749, "Romance"), (80, "Crime"), (10751, "Family"), (53, "Thriller"), (18, "Drama"),
]

private struct SaveOneStart: View {
    var onStart: (SaveOneMode) -> Void
    @State private var year = 1994
    @State private var game = SaveOneGame.save

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Text(game == .save ? "SAVE ONE." : "HIGHEST RATED?")
                    .font(.mono(36, bold: true, relativeTo: .largeTitle))
                    .contentTransition(.opacity)
                Picker("Game", selection: $game.animation(.smooth)) {
                    Text("Save one").tag(SaveOneGame.save)
                    Text("Highest rated").tag(SaveOneGame.rate)
                }
                .pickerStyle(.segmented)
                Text(game == .save
                     ? "Six films from one year. You keep one, and the rest go. Then see how the crowd rated all six. Half the fun is remembering where you were when you saw them."
                     : "Six films from one year. Pick the one people rated highest on TMDB, then see the order.")
                    .font(.mono(14))
                    .foregroundStyle(Theme.inkMute)
                    .lineSpacing(4)

                VStack(alignment: .leading, spacing: 14) {
                    Eyebrow("By year")
                    HStack {
                        stepButton("arrow.left") { year = max(firstYear, year - 1) }
                        Spacer()
                        Text(String(year))
                            .font(.mono(44, bold: true))
                            .contentTransition(.numericText(value: Double(year)))
                        Spacer()
                        stepButton("arrow.right") { year = min(lastYear, year + 1) }
                    }
                    .sensoryFeedback(.selection, trigger: year)
                    HStack(spacing: 10) {
                        Button { onStart(SaveOneMode(by: .year(year), game: game)) } label: {
                            Text("Start in \(String(year))").pill(filled: true)
                        }
                        Button { onStart(SaveOneMode(by: .year(Int.random(in: firstYear...lastYear)), game: game)) } label: {
                            Text("Surprise me").pill()
                        }
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Eyebrow("By kind of film")
                    FlowChips(items: genres.map(\.name)) { i in
                        let decades = (lastYear - 1970) / 10 + 1
                        onStart(SaveOneMode(by: .genre(genres[i].id, decade: 1970 + 10 * Int.random(in: 0..<decades)), game: game))
                    }
                }

                Text("Posters and film data from TMDB.")
                    .font(.mono(11))
                    .foregroundStyle(Theme.inkMute)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
        }
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation(.smooth) { action() } }) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .frame(width: 48, height: 48)
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

private struct SaveOnePlay: View {
    let all: [SaveOneFilm]
    @Binding var mode: SaveOneMode

    @Environment(ContentStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var films: [SaveOneFilm] = []
    @State private var title = ""
    @State private var chosen: SaveOneFilm?
    @State private var count = 1
    @State private var score = (right: 0, played: 0)
    @State private var revealed = false
    @State private var feedback = 0
    @State private var won = false

    private var rate: Bool { mode.game == .rate }
    private var top: SaveOneFilm? {
        films.max { a, b in a.r != b.r ? a.r < b.r : a.v < b.v }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Eyebrow("Round \(count)")
                    Spacer()
                    Eyebrow(rate ? (score.played > 0 ? "\(score.right) of \(score.played) right" : "Pick the top one")
                            : chosen != nil ? "Saved" : "Pick one", color: Theme.red)
                }
                Text(title.uppercased())
                    .font(.mono(36, bold: true, relativeTo: .largeTitle))
                    .contentTransition(.numericText())

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                    ForEach(Array(films.enumerated()), id: \.element.id) { i, f in
                        poster(f, index: i)
                    }
                }

                if let chosen, let top {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verdict(chosen, top)).font(.mono(15)).lineSpacing(4)
                        Text("Audience ratings out of 10, from TMDB users.").font(.mono(11)).foregroundStyle(Theme.inkMute)
                        if let id = store.content.links.first(where: { $0.value.tmdb == chosen.id })?.key {
                            NavigationLink(value: Route.moment(id)) {
                                Text("There’s a moment for \(chosen.t) →").font(.mono(13, bold: true)).foregroundStyle(Theme.red)
                            }
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                HStack(spacing: 10) {
                    Button { step(-1) } label: { Text(isYear ? "← Year before" : "← Decade before").pill() }
                    Button { step(1) } label: { Text(isYear ? "Next year →" : "Next decade →").pill(filled: true) }
                }
                .buttonStyle(.plain)
                Button(chosen == nil ? "Show me six others" : "Six more from \(title)") { newRound(sameTitle: true) }
                    .font(.mono(13, bold: true))
                    .foregroundStyle(Theme.inkMute)

                if case .year(let y) = mode.by, let ours = store.schedule.first(where: { $0.year == y }) {
                    NavigationLink(value: Route.moment(ours.id)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Eyebrow("Also in \(String(y))", color: Theme.red)
                            Text(ours.title).font(.mono(16, bold: true))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Text("Posters and film data from TMDB.").font(.mono(11)).foregroundStyle(Theme.inkMute)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
        }
        .sensoryFeedback(trigger: feedback) { _, _ in rate ? (won ? .success : .error) : .impact(weight: .heavy) }
        .onAppear { newRound(sameTitle: false) }
        #if DEBUG
        .task { await autoplay() }
        #endif
        .onChange(of: mode) { _, _ in
            count += 1
            newRound(sameTitle: false)
        }
    }

    #if DEBUG
    /// -autoplay YES: picks, moves on, reshuffles and switches games by itself.
    private func autoplay() async {
        guard UserDefaults.standard.bool(forKey: "autoplay") else { return }
        for round in 0..<12 {
            try? await Task.sleep(for: .seconds(0.9))
            if let f = films.randomElement() { pick(f) }
            try? await Task.sleep(for: .seconds(1.2))
            switch round % 4 {
            case 0: step(1)
            case 1: step(-1)
            case 2: newRound(sameTitle: true)
            default: withAnimation(.smooth) { mode = SaveOneMode(by: .genre(27, decade: 1980), game: mode.game == .save ? .rate : .save) }
            }
        }
        print("AUTOPLAY saveone rounds done")
        NotificationCenter.default.post(name: .init("autoplayChange"), object: nil)
    }
    #endif

    private func pick(_ f: SaveOneFilm) {
        guard chosen == nil else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.6)) { chosen = f }
        if rate {
            won = f.id == top?.id
            score = (score.right + (won ? 1 : 0), score.played + 1)
        }
        feedback += 1
        withAnimation(.smooth(duration: 0.6).delay(0.5)) { revealed = true }
    }

    private var isYear: Bool {
        if case .year = mode.by { true } else { false }
    }

    private func poster(_ f: SaveOneFilm, index i: Int) -> some View {
        let kept = chosen?.id == f.id
        let isTop = f.id == top?.id
        return Button { pick(f) } label: {
            VStack(alignment: .leading, spacing: 6) {
                AsyncImage(url: f.poster) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.paperRaised
                }
                .aspectRatio(2 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(kept ? Theme.red : .clear, lineWidth: 3))
                .overlay(alignment: .bottom) {
                    if revealed {
                        VStack(alignment: .leading, spacing: 4) {
                            GeometryReader { g in
                                Capsule().fill(Theme.ink.opacity(0.25))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(isTop ? Theme.red : Theme.ink)
                                            .frame(width: g.size.width * f.r / 10)
                                    }
                            }
                            .frame(height: 4)
                            Text("\(String(format: "%.1f", f.r))\(Text(isTop ? " · TOP" : "").foregroundStyle(Theme.red).font(.mono(10, bold: true)))")
                                .font(.mono(14, bold: true))
                                .foregroundStyle(Theme.ink)
                        }
                        .padding(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(LinearGradient(colors: [.clear, Theme.paper.opacity(0.85)], startPoint: .top, endPoint: .bottom))
                        .transition(.opacity.combined(with: .offset(y: 8)).animation(.easeOut(duration: 0.4).delay(Double(i) * 0.09)))
                    }
                }
                .overlay(alignment: .top) {
                    if kept {
                        Text(rate ? (isTop ? "RIGHT" : "YOUR PICK") : "SAVED")
                            .font(.mono(10, bold: true))
                            .tracking(1.5)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(Theme.paper)
                            .background(Theme.red, in: .rect(cornerRadius: 3))
                            .rotationEffect(.degrees(-6))
                            .padding(.top, 10)
                            .transition(.scale(scale: 1.6).combined(with: .opacity))
                    }
                }
                Text(f.t.uppercased() + (isYear ? "" : " · \(f.y)"))
                    .font(.mono(10, bold: true))
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
            .saturation(chosen != nil && !kept ? 0.4 : 1)
            .opacity(chosen != nil && !kept ? 0.7 : 1)
            .scaleEffect(kept ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(chosen == nil)
        .accessibilityLabel("Save \(f.t), \(String(f.y))")
    }

    private func verdict(_ chosen: SaveOneFilm, _ top: SaveOneFilm) -> String {
        let r = { (f: SaveOneFilm) in String(format: "%.1f", f.r) }
        if rate {
            return chosen.id == top.id
                ? "Right. \(top.t) is the highest rated of the six, at \(r(top))."
                : "It was \(top.t), at \(r(top)). \(chosen.t) has \(r(chosen))."
        }
        return chosen.id == top.id
            ? "You saved \(chosen.t), and so would the crowd. It’s the highest rated of the six."
            : "You saved \(chosen.t) (\(r(chosen))). The crowd’s favourite was \(top.t) (\(r(top)))."
    }

    private func step(_ d: Int) {
        withAnimation(.smooth) {
            switch mode.by {
            case .year(let y):
                let n = y + d
                mode.by = .year(n > lastYear ? firstYear : max(firstYear, n))
            case .genre(let g, let decade):
                let n = decade + 10 * d
                mode.by = .genre(g, decade: n > lastYear ? 1970 : max(1970, n))
            }
        }
    }

    private func newRound(sameTitle: Bool) {
        let pool: [SaveOneFilm]
        switch mode.by {
        case .year(let y):
            pool = Array(all.filter { $0.y == y }.prefix(18))
            title = String(y)
        case .genre(let g, let decade):
            let ranked = all.filter { $0.g.contains(g) && $0.y >= decade && $0.y < decade + 10 }
                .sorted { (SaveOneFilm.rank[$0.id] ?? 99) < (SaveOneFilm.rank[$1.id] ?? 99) }
            pool = Array(ranked.prefix(30))
            title = "\(genres.first { $0.id == g }?.name ?? ""), \(decade)s"
        }
        withAnimation(.smooth) {
            chosen = nil
            revealed = false
            films = Array(pool.shuffled().prefix(6))
        }
    }
}

/// Chips that wrap onto as many lines as they need.
struct FlowChips: View {
    let items: [String]
    var onTap: (Int) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, name in
                Button { onTap(i) } label: {
                    Text(name.uppercased())
                        .font(.mono(11, bold: true))
                        .tracking(1.2)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.2))
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let s = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(s))
                x += s.width + spacing
            }
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0; var y: CGFloat = 0 }

    private func arrange(_ maxWidth: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for i in subviews.indices {
            let s = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].items.isEmpty, rows[rows.count - 1].width + spacing + s.width > maxWidth {
                let y = rows[rows.count - 1].y + rows[rows.count - 1].height + spacing
                rows.append(Row(y: y))
            }
            var r = rows[rows.count - 1]
            r.width += (r.items.isEmpty ? 0 : spacing) + s.width
            r.height = max(r.height, s.height)
            r.items.append(i)
            rows[rows.count - 1] = r
        }
        return rows
    }
}
