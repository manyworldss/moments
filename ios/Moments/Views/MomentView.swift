import SwiftUI
import MapKit

/// One moment: title, place and year, the still (or scoreboard and photo),
/// the song, the read, the place on its map, the facts, your note, and a few
/// doors out. The first open each day arrives on a split-flap board.
struct MomentView: View {
    let moment: Moment
    var eyebrow: String?
    /// Shown when browsing a kind: steps to the next one.
    var onAnother: (() -> Void)?

    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var board: Bool?
    @State private var stamped = 0
    /// The first visit's stamp, pressed onto the page once the board clears.
    @State private var newStamp = false
    @State private var stampPhase = StampPhase.off
    enum StampPhase { case off, lifted, pressed, filed }
    // -explore YES opens the map full screen (for checking it in the simulator).
    @State private var exploring = UserDefaults.standard.bool(forKey: "explore")
    @Namespace private var mapZoom

    private var links: Links? { store.content.links[moment.id] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                media
                if let song = links?.song {
                    SongRow(song: song)
                        .modifier(Arrive(on: arrived, step: 2, reduce: reduceMotion))
                }
                read
                place.modifier(Arrive(on: arrived, step: 4 + (moment.read?.count ?? 0), reduce: reduceMotion))
                fields.modifier(Arrive(on: arrived, step: 5 + (moment.read?.count ?? 0), reduce: reduceMotion))
                if !(moment.read?.isEmpty == false), let thesis = moment.locationThesis {
                    Text(thesis).font(.mono(15)).lineSpacing(5)
                }
                WhereWereYou(moment: moment)
                PairedWith(moment: moment)
                AlsoHere(moment: moment)
                if let onAnother {
                    Button(action: onAnother) {
                        Text("Another \(moment.kind.label.lowercased())").pill()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 48)
        }
        .scrollDismissesKeyboard(.interactively)
        .paper()
        .navigationTitle(moment.kind.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    passport.toggleSave(moment.id)
                } label: {
                    Image(systemName: passport.isSaved(moment.id) ? "heart.fill" : "heart")
                        .foregroundStyle(passport.isSaved(moment.id) ? Theme.red : Theme.ink)
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel(passport.isSaved(moment.id) ? "Saved" : "Save")
                .sensoryFeedback(.impact(weight: .medium), trigger: passport.isSaved(moment.id))
            }
        }
        .overlay {
            if board == true {
                ArrivalBoard(moment: moment) { land() }
                    .transition(.opacity.combined(with: .offset(y: -20)))
            }
        }
        .overlay { stampOverlay }
        .toolbarVisibility(board == true ? .hidden : .automatic, for: .navigationBar, .tabBar)
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: stamped)
        .onAppear {
            // Opening a moment stamps it into the passport; the first time,
            // you see and feel it, once the arrival board has cleared.
            if passport.stamp(moment.id) { newStamp = true }
            guard board == nil else { return }
            let show = passport.firstToday("arrive-\(moment.id)", reduceMotion: reduceMotion)
            board = show
            if show {
                Task {
                    try? await Task.sleep(for: .seconds(1.9))
                    land()
                }
            } else {
                arrived = true
                pressStamp()
            }
        }
    }

    private func land() {
        guard board == true else { return }
        withAnimation(.smooth(duration: 0.45)) { board = false }
        arrived = true
        pressStamp()
    }

    /// Lifted, pressed down with a thud, held, then filed away toward the passport.
    private func pressStamp() {
        guard newStamp, !reduceMotion else { return }
        newStamp = false
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            stampPhase = .lifted
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.spring(response: 0.32, dampingFraction: 0.62)) { stampPhase = .pressed }
            try? await Task.sleep(for: .milliseconds(140))
            stamped += 1
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeIn(duration: 0.5)) { stampPhase = .filed }
            try? await Task.sleep(for: .milliseconds(520))
            stampPhase = .off
        }
    }

    @ViewBuilder private var stampOverlay: some View {
        if stampPhase != .off, let day = passport.stamps[moment.id] {
            let pressed = stampPhase == .pressed
            ZStack {
                Theme.paper.opacity(pressed ? 0.93 : 0).ignoresSafeArea()
                VStack(spacing: 18) {
                    Stamp(moment: moment, day: day, city: store.placeName(moment))
                        .frame(width: 210)
                        .scaleEffect(stampPhase == .lifted ? 2.3 : stampPhase == .filed ? 0.2 : 1)
                        .rotationEffect(.degrees(stampPhase == .lifted ? -16 : 0))
                        .offset(y: stampPhase == .filed ? 460 : 0)
                        .opacity(stampPhase == .lifted ? 0 : 1)
                    VStack(spacing: 6) {
                        Eyebrow("Stamped in your passport", color: Theme.red)
                        Text("\(passport.stamps.count) \(passport.stamps.count == 1 ? "place" : "places") visited")
                            .font(.mono(16, bold: true))
                            .contentTransition(.numericText())
                    }
                    .opacity(pressed ? 1 : 0)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow(eyebrow ?? moment.kind.label)
                Spacer()
                Eyebrow((moment.draft == true ? "Draft · " : "") + moment.categoryLabel, color: Theme.color(for: moment.kind))
            }
            Text(moment.title.uppercased())
                .font(.mono(30, bold: true, relativeTo: .largeTitle))
                .fixedSize(horizontal: false, vertical: true)
            WhereLine(moment: moment)
            if let day = passport.stamps[moment.id], stampPhase == .off || stampPhase == .filed {
                Text("Visited \(formatDay(day))".uppercased())
                    .font(.mono(10, bold: true))
                    .tracking(1.5)
                    .foregroundStyle(Theme.color(for: moment.kind))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.color(for: moment.kind), lineWidth: 1.2))
                    .rotationEffect(.degrees(-2))
                    .padding(.top, 2)
                    .transition(.scale(scale: 1.4).combined(with: .opacity))
            }
        }
        .padding(.top, 8)
        .modifier(Arrive(on: arrived, step: 0, reduce: reduceMotion))
    }

    @ViewBuilder private var media: some View {
        if moment.kind == .film {
            if let url = store.stillURL(moment.id), let still = store.content.stills[moment.id] {
                Framed(
                    url: url,
                    aspect: moment.aspect,
                    imageSize: CGSize(width: still.width, height: still.height),
                    focus: focusPoint(still.focus),
                    tag: moment.film?.aspectRatio
                ) {
                    Text("Image from TMDB")
                }
                .modifier(Arrive(on: arrived, step: 1, reduce: reduceMotion))
            }
        } else {
            VStack(alignment: .leading, spacing: 20) {
                if let board = moment.event?.board {
                    Scoreboard(board: board, color: Theme.color(for: moment.kind))
                        .modifier(Arrive(on: arrived, step: 1, reduce: reduceMotion))
                }
                if let url = store.photoURL(moment.id), let photo = store.content.photos[moment.id] {
                    let ratio = min(1.9, max(0.8, photo.width / photo.height))
                    Framed(url: url, aspect: ratio, imageSize: CGSize(width: photo.width, height: photo.height), focus: focusPoint(photo.focus)) {
                        PhotoCredit(photo: photo)
                    }
                    .modifier(Arrive(on: arrived, step: 2, reduce: reduceMotion))
                }
            }
        }
    }

    @ViewBuilder private var read: some View {
        if let paras = moment.read, !paras.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(paras.enumerated()), id: \.offset) { i, p in
                    Text(p)
                        .font(.mono(15, relativeTo: .body))
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                        .modifier(Arrive(on: arrived, step: 3 + i, reduce: reduceMotion))
                }
                if moment.readDraft == true {
                    Eyebrow("Draft, not yet checked")
                }
            }
        }
    }

    private var place: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Eyebrow("The place")
                Spacer()
                YearRoll(year: moment.year, size: 22)
                    .foregroundStyle(Theme.red)
            }
            Button { exploring = true } label: {
                CityMapView(momentId: moment.id)
                    .overlay(alignment: .topTrailing) {
                        Label("Explore", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.mono(11, bold: true))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .glassEffect(.regular, in: .capsule)
                            .padding(8)
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: "map", in: mapZoom)
            .accessibilityHint("Opens the map full screen to move around in")
            .fullScreenCover(isPresented: $exploring) {
                MapScreen(moment: moment)
                    .navigationTransition(.zoom(sourceID: "map", in: mapZoom))
            }
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow("Location")
                    Text(moment.place.label(" | ")).font(.mono(15, bold: true))
                    Text(moment.place.coordsLabel).font(.mono(12)).foregroundStyle(Theme.inkMute)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Eyebrow(moment.kind == .film ? "Year set" : "Date")
                    Text(moment.kind == .film ? "Released \(String(moment.yearReleased ?? moment.year))" : formatDay(moment.date ?? ""))
                        .font(.mono(12))
                        .foregroundStyle(Theme.inkMute)
                }
            }
            StandHere(coordinate: moment.place.coordinate)
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(moment.fields, id: \.label) { row in
                HStack(alignment: .firstTextBaseline) {
                    Eyebrow(row.label, color: Theme.red)
                    Spacer(minLength: 16)
                    Text(row.value)
                        .font(.mono(14, bold: true))
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
            }
            HStack(spacing: 20) {
                if let tmdb = links?.tmdb {
                    Link("Letterboxd ↗", destination: URL(string: "https://letterboxd.com/tmdb/\(tmdb)/")!)
                }
                if let imdb = links?.imdb {
                    Link("IMDb ↗", destination: URL(string: "https://www.imdb.com/title/\(imdb)/")!)
                }
            }
            .font(.mono(13, bold: true))
            .tint(Theme.red)
            .padding(.top, 14)
        }
    }
}

/// The arrival: a split-flap board flips to the city and the year, then the
/// moment builds itself in. Tap to skip.
struct ArrivalBoard: View {
    let moment: Moment
    var onSkip: () -> Void
    @State private var start = Date.now
    @State private var landedAll = false

    private static let flaps = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

    var body: some View {
        let city = (moment.place.cityName.isEmpty ? moment.place.country : moment.place.cityName).uppercased()
        let rows = [("Now arriving", city, 6.0), ("Year", String(moment.year), 12.0)]
        let width = max(10, city.count, 4)
        ZStack(alignment: .bottom) {
            Theme.paper.ignoresSafeArea()
            TimelineView(.animation(minimumInterval: 0.045)) { tl in
                let tick = tl.date.timeIntervalSince(start) / 0.045
                VStack(alignment: .leading, spacing: 26) {
                    Eyebrow(moment.kind.label, color: Theme.red)
                    ForEach(rows, id: \.0) { label, text, begin in
                        VStack(alignment: .leading, spacing: 8) {
                            Eyebrow(label)
                            HStack(spacing: 3) {
                                ForEach(0..<width, id: \.self) { i in
                                    let chars = Array(text)
                                    let target = i < chars.count ? chars[i] : " "
                                    let landed = tick >= begin + Double(i) * 1.4
                                    let spin = Self.flaps[(Int(tick) * 7 + i * 13) % Self.flaps.count]
                                    let ch = landed || target == " " ? target : tick < begin - 4 ? " " : spin
                                    Text(String(ch))
                                        .font(.mono(22, bold: true))
                                        .frame(maxWidth: 30)
                                        .frame(height: 40)
                                        .background(Theme.paperRaised, in: .rect(cornerRadius: 3))
                                        .overlay(Theme.paper.frame(height: 1))
                                        .foregroundStyle(landed ? Theme.ink : Theme.inkMute)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onChange(of: tick >= 12 + Double(width) * 1.4) { _, done in landedAll = done }
            }
            Eyebrow("Tap to skip").padding(.bottom, 24).opacity(0.7)
        }
        .contentShape(.rect)
        .onTapGesture(perform: onSkip)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.6), trigger: landedAll)
        .accessibilityElement()
        .accessibilityLabel("Arriving in \(moment.place.label()), \(String(moment.year)). Tap to skip.")
        .accessibilityAddTraits(.isButton)
    }
}

/// Fades and lifts parts of the page in, one after another, when a moment opens.
struct Arrive: ViewModifier {
    let on: Bool
    let step: Int
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduce ? 0 : 12)
            .animation(reduce ? .easeOut(duration: 0.2) : .smooth(duration: 0.6).delay(0.12 * Double(step)), value: on)
    }
}

/// Apple Maps' street-level view of the spot, where Look Around covers it.
struct StandHere: View {
    let coordinate: CLLocationCoordinate2D
    @State private var scene: MKLookAroundScene?

    var body: some View {
        Group {
            if let scene {
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow("Stand here today")
                    LookAroundPreview(initialScene: scene, allowsNavigation: true, badgePosition: .bottomTrailing)
                        .frame(height: 200)
                        .clipShape(.rect(cornerRadius: 4))
                }
                .transition(.opacity)
            }
        }
        .task {
            let found = try? await MKLookAroundSceneRequest(coordinate: coordinate).scene
            withAnimation { scene = found }
        }
    }
}

/// A private note: where you were when you saw it, or when it happened.
struct WhereWereYou: View {
    let moment: Moment
    @Environment(Passport.self) private var passport
    @State private var text = ""
    @State private var loaded = false
    @FocusState private var focused: Bool

    var body: some View {
        let saved = passport.note(moment.id)
        let pending = loaded && text != saved && !(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && saved.isEmpty)
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("Where were you?")
            TextField(
                moment.kind == .film
                    ? "Where were you when you first saw it, and who were you with?"
                    : "Where were you when it happened, or when you first saw it?",
                text: $text,
                axis: .vertical
            )
            .font(.mono(15))
            .lineLimit(2...)
            .focused($focused)
            .padding(14)
            .background(Theme.paperRaised, in: .rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(focused ? Theme.ink.opacity(0.6) : Theme.line, lineWidth: 1))
            Text(pending ? "Saving…" : saved.isEmpty ? "Only you can see this. It stays on this phone." : "Saved on this phone only.")
                .font(.mono(11))
                .foregroundStyle(Theme.inkMute)
        }
        .onAppear {
            text = saved
            loaded = true
        }
        .task(id: text) {
            // Save a moment after typing stops.
            guard loaded, text != passport.note(moment.id) else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            passport.writeNote(moment.id, text)
        }
    }
}

/// A hand-picked partner: two moments that belong together.
struct PairedWith: View {
    let moment: Moment
    @Environment(ContentStore.self) private var store

    var body: some View {
        if let p = moment.pairsWith, let other = store.byId[p.id] {
            NavigationLink(value: Route.moment(other.id)) {
                HStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Circle().fill(Theme.color(for: moment.kind)).frame(width: 10)
                        Circle().fill(Theme.color(for: other.kind)).frame(width: 10)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow("Pairs with", color: Theme.red)
                        Text(other.title).font(.mono(16, bold: true))
                        Text(p.note).font(.mono(13)).foregroundStyle(Theme.inkMute).lineSpacing(3)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").foregroundStyle(Theme.inkMute)
                }
                .padding(16)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Around the same time, and nearby: a few doors out of this moment, then it ends.
struct AlsoHere: View {
    let moment: Moment
    @Environment(ContentStore.self) private var store

    var body: some View {
        let skip = { (r: (Moment, String)) in r.0.id != moment.pairsWith?.id }
        let groups = [
            ("Around \(String(moment.year))", Array(store.aroundTheSameTime(moment, n: 3).filter(skip).prefix(2))),
            ("Near \(store.placeName(moment))", Array(store.nearby(moment, n: 3).filter(skip).prefix(2))),
        ].filter { !$0.1.isEmpty }
        VStack(alignment: .leading, spacing: 24) {
            ForEach(groups, id: \.0) { title, items in
                VStack(alignment: .leading, spacing: 0) {
                    Eyebrow(title).padding(.bottom, 6)
                    ForEach(items, id: \.0.id) { m, note in
                        NavigationLink(value: Route.moment(m.id)) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Eyebrow("\(m.kind.label) · \(note)", color: Theme.color(for: m.kind))
                                    Text(m.title).font(.mono(15, bold: true))
                                    Text("\(store.placeName(m)) / \(String(m.year))").font(.mono(12)).foregroundStyle(Theme.inkMute)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "arrow.right").foregroundStyle(Theme.inkMute)
                            }
                            .padding(.vertical, 12)
                            .overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// A moment's map, full screen: pinch, drag and double-tap around the place,
/// with street names appearing as you go in.
struct MapScreen: View {
    let moment: Moment
    @Environment(ContentStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CityMapView(momentId: moment.id, explore: true)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.placeName(moment).uppercased()).font(.mono(15, bold: true))
                        Text("\(moment.title) / \(String(moment.year))").font(.mono(11)).foregroundStyle(Theme.inkMute).lineLimit(1)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Close the map")
                }
                .padding(.horizontal, 16)
            }
            .overlay(alignment: .bottomLeading) {
                Text("© OpenStreetMap contributors")
                    .font(.mono(9))
                    .foregroundStyle(Theme.inkMute)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.paper.opacity(0.7), in: .capsule)
                    .padding(16)
            }
            .foregroundStyle(Theme.ink)
            .statusBarHidden()
    }
}
