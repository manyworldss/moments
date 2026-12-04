import AVFoundation
import SwiftUI

/// Save one: nine well-known films or albums from one year (or films of one
/// kind in one decade). Keep one; the rest go. Or pick the one rated highest.
/// The fun is the rush of memories from seeing them together.
struct SaveOneView: View {
    @State private var mode: SaveOneMode? = {
        #if DEBUG
        // -saveYear 1994 starts a round straight away; -saveAlbums YES with albums.
        let y = UserDefaults.standard.integer(forKey: "saveYear")
        if y > 0 { return SaveOneMode(media: UserDefaults.standard.bool(forKey: "saveAlbums") ? .albums : .films, by: .year(y), game: .save) }
        #endif
        return nil
    }()

    var body: some View {
        Group {
            if let current = mode {
                // Never force-unwrap here: SwiftUI can redraw this once more
                // after "Change" clears the mode, which would crash.
                SaveOnePlay(mode: Binding(get: { mode ?? current }, set: { mode = $0 }))
            } else {
                SaveOneStart { mode = $0 }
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
                mode = SaveOneMode(media: .albums, by: .year(1999), game: .save)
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

// MARK: The lists

struct SaveOneFilm: Decodable, Identifiable, Hashable {
    let id: Int
    let t: String
    let y: Int
    let g: [Int]
    let p: String
    let r: Double
    let v: Int

    /// The bundled film list (from web/src/saveone.json), most voted first within each year.
    static let all: [SaveOneFilm] = load("saveone")

    /// A film's place in its year's list (0 = most voted).
    static let rank: [Int: Int] = {
        var out: [Int: Int] = [:]
        var prev: SaveOneFilm?
        for f in all {
            out[f.id] = prev?.y == f.y ? (out[prev?.id ?? 0] ?? 0) + 1 : 0
            prev = f
        }
        return out
    }()
}

/// An album, from web/src/albums.json (built by web/scripts/build-albums.mjs):
/// the year's best-known albums, most played first.
struct SaveOneAlbum: Decodable, Identifiable, Hashable {
    let id: Int
    let t: String
    /// Artist
    let a: String
    let y: Int
    /// Cover (Deezer)
    let c: String
    /// The most played track (a Deezer id) and its title.
    let k: Int
    let s: String
    /// Critics' score: the average of the reviews on the album's Wikipedia page, out of 10.
    let cr: Double?
    /// How many reviews that average is of.
    let n: Int?
    /// Pitchfork's score, where it reviewed the album.
    let pf: Double?

    static let all: [SaveOneAlbum] = load("albums")
}

private func load<T: Decodable>(_ name: String) -> [T] {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
          let data = try? Data(contentsOf: url) else { return [] }
    return (try? JSONDecoder().decode([T].self, from: data)) ?? []
}

/// One of the nine on the table, film or album.
struct SaveOneItem: Identifiable, Hashable {
    let id: Int
    let title: String
    /// The artist, for albums.
    let by: String?
    let year: Int
    let image: URL?
    let square: Bool
    /// Out of 10. Films: TMDB's audience. Albums: the critics' average.
    let score: Double?
    /// Breaks ties: film votes, or how many reviews.
    let weight: Int
    let pitchfork: Double?
    /// For albums: the most played song, to preview.
    let song: (id: Int, title: String)?

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    init(_ f: SaveOneFilm) {
        id = f.id; title = f.t; by = nil; year = f.y
        image = URL(string: "https://image.tmdb.org/t/p/w342\(f.p)")
        square = false; score = f.r; weight = f.v; pitchfork = nil; song = nil
    }

    init(_ a: SaveOneAlbum) {
        id = a.id; title = a.t; by = a.a; year = a.y
        image = URL(string: a.c.replacingOccurrences(of: "1000x1000", with: "500x500"))
        square = true; score = a.cr; weight = a.n ?? 0; pitchfork = a.pf; song = (a.k, a.s)
    }
}

enum SaveOneGame { case save, rate }
enum SaveOneMedia: String { case films, albums }

struct SaveOneMode: Equatable {
    enum By: Equatable {
        case year(Int)
        case genre(Int, decade: Int)
    }
    var media: SaveOneMedia = .films
    var by: By
    var game: SaveOneGame
}

private let roundSize = 9
private let firstYear = 1970
private let lastYear = Calendar.current.component(.year, from: .now) - 1
private let genres: [(id: Int, name: String)] = [
    (35, "Comedy"), (27, "Horror"), (878, "Sci-fi"), (16, "Animation"), (28, "Action"),
    (10749, "Romance"), (80, "Crime"), (10751, "Family"), (53, "Thriller"), (18, "Drama"),
]

// MARK: Start

private struct SaveOneStart: View {
    var onStart: (SaveOneMode) -> Void
    @AppStorage("saveOneMedia") private var media = SaveOneMedia.films
    @State private var year = 1994
    @State private var game = SaveOneGame.save

    private var noun: String { media == .films ? "films" : "albums" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Text(game == .save ? "SAVE ONE." : "HIGHEST RATED?")
                    .font(.mono(36, bold: true, relativeTo: .largeTitle))
                    .contentTransition(.opacity)
                VStack(spacing: 10) {
                    Picker("Films or albums", selection: $media.animation(.smooth)) {
                        Text("Films").tag(SaveOneMedia.films)
                        Text("Albums").tag(SaveOneMedia.albums)
                    }
                    Picker("Game", selection: $game.animation(.smooth)) {
                        Text("Save one").tag(SaveOneGame.save)
                        Text("Highest rated").tag(SaveOneGame.rate)
                    }
                }
                .pickerStyle(.segmented)
                Text(description)
                    .font(.mono(14))
                    .foregroundStyle(Theme.inkMute)
                    .lineSpacing(4)
                    .contentTransition(.opacity)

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
                        Button { onStart(SaveOneMode(media: media, by: .year(year), game: game)) } label: {
                            Text("Start in \(String(year))").pill(filled: true)
                        }
                        Button { onStart(SaveOneMode(media: media, by: .year(Int.random(in: firstYear...lastYear)), game: game)) } label: {
                            Text("Surprise me").pill()
                        }
                    }
                    .buttonStyle(.plain)
                }

                if media == .films {
                    VStack(alignment: .leading, spacing: 14) {
                        Eyebrow("By kind of film")
                        FlowChips(items: genres.map(\.name)) { i in
                            let decades = (lastYear - 1970) / 10 + 1
                            onStart(SaveOneMode(media: .films, by: .genre(genres[i].id, decade: 1970 + 10 * Int.random(in: 0..<decades)), game: game))
                        }
                    }
                    .transition(.opacity)
                }

                Text(media == .films ? "Posters and film data from TMDB." : "Covers and song previews from Deezer. Critics’ scores from the reviews listed on each album’s Wikipedia page.")
                    .font(.mono(11))
                    .foregroundStyle(Theme.inkMute)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
        }
    }

    private var description: String {
        switch (media, game) {
        case (.films, .save): "Nine films from one year. You keep one, and the rest go. Then see how the crowd rated all nine. Half the fun is remembering where you were when you saw them."
        case (.films, .rate): "Nine films from one year. Pick the one people rated highest on TMDB, then see the order."
        case (.albums, .save): "Nine albums from one year. You keep one, and the rest go. Tap ▶ on a cover to hear its biggest song. Then see what the critics gave all nine."
        case (.albums, .rate): "Nine albums from one year. Pick the one the critics rated highest, then see the order. Tap ▶ on a cover to hear its biggest song."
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

// MARK: Play

private struct SaveOnePlay: View {
    @Binding var mode: SaveOneMode

    @Environment(ContentStore.self) private var store
    @State private var items: [SaveOneItem] = []
    @State private var title = ""
    @State private var chosen: SaveOneItem?
    @State private var count = 1
    @State private var score = (right: 0, played: 0)
    @State private var revealed = false
    @State private var feedback = 0
    @State private var won = false
    @State private var preview = SongPreview()

    private var rate: Bool { mode.game == .rate }
    private var albums: Bool { mode.media == .albums }
    private var top: SaveOneItem? {
        items.filter { $0.score != nil }.max { a, b in a.score != b.score ? (a.score ?? 0) < (b.score ?? 0) : a.weight < b.weight }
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
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                        tile(item, index: i)
                    }
                }

                if let playing = preview.playing, let item = items.first(where: { $0.song?.id == playing }) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: !preview.loading)
                        Text("\(item.song?.title ?? "") · \(item.by ?? "")").lineLimit(1)
                    }
                    .font(.mono(12, bold: true))
                    .foregroundStyle(Theme.red)
                    .transition(.opacity)
                }

                if let chosen, let top {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verdict(chosen, top)).font(.mono(15)).lineSpacing(4)
                        Text(albums ? "Critics’ scores out of 10: the average of the reviews listed on each album’s Wikipedia page. Pitchfork’s own score where it reviewed the album."
                             : "Audience ratings out of 10, from TMDB users.")
                            .font(.mono(11)).foregroundStyle(Theme.inkMute).lineSpacing(3)
                        if !albums, let id = store.content.links.first(where: { $0.value.tmdb == chosen.id })?.key {
                            NavigationLink(value: Route.moment(id)) {
                                Text("There’s a moment for \(chosen.title) →").font(.mono(13, bold: true)).foregroundStyle(Theme.red)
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
                Button(chosen == nil ? "Show me nine others" : "Nine more from \(title)") { newRound(sameTitle: true) }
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
                Text(albums ? "Covers and song previews from Deezer." : "Posters and film data from TMDB.").font(.mono(11)).foregroundStyle(Theme.inkMute)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
            .animation(.smooth, value: preview.playing)
        }
        .sensoryFeedback(trigger: feedback) { _, _ in rate ? (won ? .success : .error) : .impact(weight: .heavy) }
        .onAppear { newRound(sameTitle: false) }
        .onDisappear { preview.stop() }
        #if DEBUG
        .task { await autoplay() }
        #endif
        .onChange(of: mode) { _, _ in
            count += 1
            newRound(sameTitle: false)
        }
    }

    #if DEBUG
    /// -autoplay YES: picks, plays a song, moves on, reshuffles and switches by itself.
    private func autoplay() async {
        guard UserDefaults.standard.bool(forKey: "autoplay") else { return }
        for round in 0..<12 {
            try? await Task.sleep(for: .seconds(0.9))
            if albums, let s = items.randomElement()?.song { preview.toggle(s.id) }
            if let f = items.randomElement() { pick(f) }
            try? await Task.sleep(for: .seconds(1.2))
            switch round % 4 {
            case 0: step(1)
            case 1: step(-1)
            case 2: newRound(sameTitle: true)
            default:
                withAnimation(.smooth) {
                    mode = SaveOneMode(media: albums ? .films : .albums, by: .year(1990 + round), game: mode.game == .save ? .rate : .save)
                }
            }
        }
        print("AUTOPLAY saveone rounds done")
        NotificationCenter.default.post(name: .init("autoplayChange"), object: nil)
    }
    #endif

    private func pick(_ item: SaveOneItem) {
        guard chosen == nil else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.6)) { chosen = item }
        if rate {
            won = item.id == top?.id
            score = (score.right + (won ? 1 : 0), score.played + 1)
        }
        feedback += 1
        withAnimation(.smooth(duration: 0.6).delay(0.5)) { revealed = true }
    }

    private var isYear: Bool {
        if case .year = mode.by { true } else { false }
    }

    private func tile(_ item: SaveOneItem, index i: Int) -> some View {
        let kept = chosen?.id == item.id
        let isTop = item.id == top?.id
        return VStack(alignment: .leading, spacing: 6) {
            Button { pick(item) } label: {
                AsyncImage(url: item.image) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.paperRaised
                }
                .aspectRatio(item.square ? 1 : 2 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: item.square ? 3 : 6))
                .overlay(RoundedRectangle(cornerRadius: item.square ? 3 : 6).strokeBorder(kept ? Theme.red : .clear, lineWidth: 3))
                .overlay(alignment: .bottom) {
                    if revealed { scoreBar(item, isTop: isTop, index: i) }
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
            }
            .buttonStyle(.plain)
            .allowsHitTesting(chosen == nil)
            .overlay(alignment: .topTrailing) {
                if let song = item.song, !revealed || kept {
                    playButton(song.id)
                }
            }
            .accessibilityLabel("\(rate ? "Pick" : "Save") \(item.title)\(item.by.map { " by \($0)" } ?? ""), \(String(item.year))")
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title.uppercased() + (isYear ? "" : " · \(item.year)"))
                    .font(.mono(10, bold: true))
                    .lineLimit(2, reservesSpace: item.by == nil)
                if let by = item.by {
                    Text(by).font(.mono(10)).foregroundStyle(Theme.inkMute).lineLimit(1)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .saturation(chosen != nil && !kept ? 0.4 : 1)
        .opacity(chosen != nil && !kept ? 0.7 : 1)
        .scaleEffect(kept ? 1.04 : 1)
    }

    private func playButton(_ id: Int) -> some View {
        let on = preview.playing == id
        return Button { preview.toggle(id) } label: {
            Image(systemName: on ? "pause.fill" : "play.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.paper)
                .frame(width: 28, height: 28)
                .background(on ? Theme.red : Theme.ink, in: .circle)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .padding(5)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(on ? "Pause the song" : "Play its biggest song")
    }

    private func scoreBar(_ item: SaveOneItem, isTop: Bool, index i: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { g in
                Capsule().fill(Theme.ink.opacity(0.25))
                    .overlay(alignment: .leading) {
                        Capsule().fill(isTop ? Theme.red : Theme.ink)
                            .frame(width: g.size.width * (item.score ?? 0) / 10)
                    }
            }
            .frame(height: 4)
            Text("\(item.score.map { String(format: "%.1f", $0) } ?? "–")\(Text(isTop ? " · TOP" : "").foregroundStyle(Theme.red).font(.mono(10, bold: true)))")
                .font(.mono(14, bold: true))
                .foregroundStyle(Theme.ink)
            if let pf = item.pitchfork {
                Text("Pitchfork \(String(format: "%.1f", pf))").font(.mono(9, bold: true)).foregroundStyle(Theme.ink.opacity(0.8))
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [.clear, Theme.paper.opacity(0.88)], startPoint: .top, endPoint: .bottom))
        .transition(.opacity.combined(with: .offset(y: 8)).animation(.easeOut(duration: 0.4).delay(Double(i) * 0.07)))
    }

    private func verdict(_ chosen: SaveOneItem, _ top: SaveOneItem) -> String {
        let r = { (x: SaveOneItem) in x.score.map { String(format: "%.1f", $0) } ?? "no score" }
        let who = albums ? "the critics" : "the crowd"
        if rate {
            return chosen.id == top.id
                ? "Right. \(top.title) is the highest rated of the nine, at \(r(top))."
                : "It was \(top.title), at \(r(top)). \(chosen.title) has \(r(chosen))."
        }
        return chosen.id == top.id
            ? "You saved \(chosen.title), and so would \(who). It’s the highest rated of the nine."
            : "You saved \(chosen.title) (\(r(chosen))). The favourite of \(who) was \(top.title) (\(r(top)))."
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
        preview.stop()
        var pool: [SaveOneItem]
        switch (mode.media, mode.by) {
        case (.albums, .year(let y)), (.albums, .genre(_, let y)):
            // The 18 best known of the year; with scores, for the rating game.
            let year = SaveOneAlbum.all.filter { $0.y == y && (!rate || $0.cr != nil) }
            pool = year.prefix(18).map(SaveOneItem.init)
            title = String(y)
        case (.films, .year(let y)):
            pool = SaveOneFilm.all.filter { $0.y == y }.prefix(18).map(SaveOneItem.init)
            title = String(y)
        case (.films, .genre(let g, let decade)):
            let ranked = SaveOneFilm.all.filter { $0.g.contains(g) && $0.y >= decade && $0.y < decade + 10 }
                .sorted { (SaveOneFilm.rank[$0.id] ?? 99) < (SaveOneFilm.rank[$1.id] ?? 99) }
            pool = ranked.prefix(30).map(SaveOneItem.init)
            title = "\(genres.first { $0.id == g }?.name ?? ""), \(decade)s"
        }
        pool.shuffle()
        withAnimation(.smooth) {
            chosen = nil
            revealed = false
            items = Array(pool.prefix(roundSize))
        }
    }
}

/// Plays one album's biggest song at a time: a 30-second Deezer preview,
/// fetched fresh through our site (Deezer's links expire).
@Observable
final class SongPreview {
    private(set) var playing: Int?
    private(set) var loading = false
    private var player: AVPlayer?
    private var ended: NSObjectProtocol?

    func toggle(_ id: Int) {
        if playing == id {
            stop()
            return
        }
        stop()
        playing = id
        loading = true
        Task {
            defer { loading = false }
            struct Track: Decodable { let preview: String }
            let url = ContentStore.site.appending(path: "deezer/track/\(id)")
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let track = try? JSONDecoder().decode(Track.self, from: data),
                  let audio = URL(string: track.preview), playing == id else {
                if playing == id { playing = nil }
                return
            }
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            let p = AVPlayer(url: audio)
            player = p
            ended = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: p.currentItem, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            }
            p.play()
        }
    }

    func stop() {
        player?.pause()
        player = nil
        if let ended { NotificationCenter.default.removeObserver(ended) }
        ended = nil
        playing = nil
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
