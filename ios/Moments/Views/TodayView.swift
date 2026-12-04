import SwiftUI

/// The home screen: today's guess (or, once played, today's moment), Save one,
/// on this day, then today's film, sport and music. Cards grow into the
/// screen they open. The first open each day starts with a short greeting.
struct TodayView: View {
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var zoom
    @Environment(Router.self) private var router
    @State private var greeting: Bool?
    @State private var risen = false

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.today) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let highlight = store.todaysMoment() {
                        let played = passport.guess(day: store.dayNumber())?.over == true
                        Group {
                            if played { feature(highlight) } else { guessCard(highlight) }
                        }
                        .modifier(Arrive(on: risen, step: 0, reduce: reduceMotion))
                    }
                    saveOneCard
                        .modifier(Arrive(on: risen, step: 1, reduce: reduceMotion))
                    ForEach(store.onThisDay()) { a in
                        onThisDay(a)
                    }
                    Eyebrow("Choose film, sport or music")
                        .padding(.top, 8)
                        .modifier(Arrive(on: risen, step: 2, reduce: reduceMotion))
                    ForEach(Array(Kind.allCases.enumerated()), id: \.element) { i, kind in
                        if let m = store.dayPick(store.list(kind)) {
                            door(kind, m)
                                .modifier(Arrive(on: risen, step: 3 + i, reduce: reduceMotion))
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .paper()
            .navigationTitle(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .toolbar { SettingsButton(shown: $router.settings) }
            .navigationBarTitleDisplayMode(.inline)
            .routes($router.today, zoom: zoom)
        }
        .overlay {
            if greeting == true {
                DepartureGreeting { dismissGreeting() }
                    .transition(.opacity.combined(with: .offset(y: -12)))
            }
        }
        .onAppear {
            #if DEBUG
            // For checking screens in the simulator: launch with -open guess, save, kind:film or m:<id>.
            if let open = UserDefaults.standard.string(forKey: "open"), router.today.isEmpty {
                router.today = [open == "guess" ? .guess : open == "save" ? .saveOne
                    : open.hasPrefix("kind:") ? .kind(Kind(rawValue: String(open.dropFirst(5))) ?? .film)
                    : .moment(String(open.dropFirst(2)))]
            }
            #endif
            guard greeting == nil else { return }
            // Not behind the welcome: on the first day, the welcome is the greeting.
            let show = passport.welcomed && passport.firstToday("greeting", reduceMotion: reduceMotion)
            greeting = show
            if show {
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    dismissGreeting()
                }
            } else {
                risen = true
            }
        }
    }

    private func dismissGreeting() {
        guard greeting == true else { return }
        withAnimation(.smooth(duration: 0.5)) { greeting = false }
        risen = true
    }

    // MARK: Cards

    private func guessCard(_ m: Moment) -> some View {
        NavigationLink(value: Route.guess) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Eyebrow("Today’s moment")
                    Spacer()
                    Eyebrow("Moments #\(store.dayNumber())", color: Theme.red)
                }
                CityMapView(momentId: m.id, detail: .bare)
                Text("WHERE IS THIS?")
                    .font(.mono(28, bold: true, relativeTo: .title))
                Text("A map with no names, from \(String(m.year)). Guess the place in three tries, then see the moment.")
                    .font(.mono(14))
                    .foregroundStyle(Theme.inkMute)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                Text("Play today’s guess →")
                    .font(.mono(13, bold: true))
                    .foregroundStyle(Theme.red)
            }
            .padding(.top, 8)
            .contentShape(.rect)
            .zoomSource("guess", in: zoom)
        }
        .buttonStyle(.plain)
    }

    private func feature(_ m: Moment) -> some View {
        let rec = passport.guess(day: store.dayNumber())
        return VStack(alignment: .leading, spacing: 14) {
            NavigationLink(value: Route.moment(m.id)) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Eyebrow("Today’s moment")
                        Spacer()
                        Eyebrow(m.kind.label, color: Theme.color(for: m.kind))
                    }
                    CityMapView(momentId: m.id)
                    Text(m.title.uppercased())
                        .font(.mono(26, bold: true, relativeTo: .title))
                        .multilineTextAlignment(.leading)
                    WhereLine(moment: m)
                    if let thesis = m.locationThesis {
                        Text(thesis)
                            .font(.mono(14))
                            .foregroundStyle(Theme.inkMute)
                            .lineSpacing(4)
                            .multilineTextAlignment(.leading)
                            .lineLimit(4)
                    }
                    Text("View moment →")
                        .font(.mono(13, bold: true))
                        .foregroundStyle(Theme.red)
                }
                .contentShape(.rect)
                .zoomSource(m.id, in: zoom)
            }
            .buttonStyle(.plain)

            NavigationLink(value: Route.guess) {
                Text("\(rec?.solved == true ? "You guessed it in \(rec!.tries.count)." : "You didn’t guess this one.") See your result →")
                    .font(.mono(13))
                    .foregroundStyle(Theme.inkMute)
                    .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .zoomSource("guess", in: zoom)
        }
        .padding(.top, 8)
    }

    private var saveOneCard: some View {
        NavigationLink(value: Route.saveOne) {
            HStack(spacing: 18) {
                ZStack {
                    ForEach(0..<3) { i in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Theme.paperRaised)
                            .strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1)
                            .frame(width: 34, height: 50)
                            .rotationEffect(.degrees(Double(i - 1) * 9))
                            .offset(x: CGFloat(i - 1) * 9)
                    }
                }
                .frame(width: 64)
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow("Save one", color: Theme.red)
                    Text("Six films, one year. Keep one.")
                        .font(.mono(16, bold: true))
                        .multilineTextAlignment(.leading)
                    Text("Play →").font(.mono(13, bold: true)).foregroundStyle(Theme.red)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(.rect)
            .zoomSource("saveone", in: zoom)
        }
        .buttonStyle(.plain)
    }

    private func onThisDay(_ m: Moment) -> some View {
        let years = Calendar.current.component(.year, from: .now) - m.year
        return NavigationLink(value: Route.moment(m.id)) {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow("On this day", color: Theme.red)
                Text(m.title).font(.mono(17, bold: true))
                Text("\(years) years ago today · \(store.placeName(m))")
                    .font(.mono(13))
                    .foregroundStyle(Theme.inkMute)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(.rect)
            .zoomSource(m.id, in: zoom)
        }
        .buttonStyle(.plain)
    }

    private func door(_ kind: Kind, _ m: Moment) -> some View {
        NavigationLink(value: Route.kind(kind)) {
            HStack(spacing: 16) {
                Rectangle()
                    .fill(Theme.color(for: kind))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(kind.label, color: Theme.color(for: kind))
                    Text(m.title)
                        .font(.mono(17, bold: true, relativeTo: .headline))
                        .multilineTextAlignment(.leading)
                    Text("\(store.placeName(m)) / \(String(m.year))")
                        .font(.mono(13, relativeTo: .subheadline))
                        .foregroundStyle(Theme.inkMute)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .foregroundStyle(Theme.inkMute)
            }
            .padding(.vertical, 16)
            .padding(.trailing, 16)
            .background(Theme.paperRaised, in: .rect(cornerRadius: 4))
            .contentShape(.rect)
            .zoomSource("door-\(kind.rawValue)", in: zoom)
        }
        .buttonStyle(.plain)
    }
}

/// "● London, United Kingdom / 1971", the dot in the moment's colour.
struct WhereLine: View {
    let moment: Moment

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Theme.color(for: moment.kind))
                .frame(width: 8, height: 8)
            Text("\(moment.place.label()) / \(String(moment.year))")
                .font(.mono(13, relativeTo: .subheadline))
                .foregroundStyle(Theme.inkMute)
                .multilineTextAlignment(.leading)
        }
    }
}

/// The first open of the day: a greeting, the date, the day's number and one
/// line from what this phone already knows. Tap to continue.
struct DepartureGreeting: View {
    var onDone: () -> Void
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @State private var shown = 0

    var body: some View {
        let rows = [greeting, Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)), "Moments #\(store.dayNumber())", personalLine]
        ZStack(alignment: .bottom) {
            Theme.paper.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
                    Text(i == 0 ? r.uppercased() : i < 3 ? r.uppercased() : r)
                        .font(i == 0 ? .mono(40, bold: true, relativeTo: .largeTitle) : .mono(i == 3 ? 16 : 13, bold: i == 2))
                        .tracking(i == 1 || i == 2 ? 1.8 : 0)
                        .foregroundStyle(i == 1 ? Theme.inkMute : i == 2 ? Theme.red : Theme.ink)
                        .opacity(shown > i ? 1 : 0)
                        .offset(y: shown > i ? 0 : 10)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.gutter)
            Eyebrow("Tap to continue").padding(.bottom, 24).opacity(0.7)
        }
        .foregroundStyle(Theme.ink)
        .contentShape(.rect)
        .onTapGesture(perform: onDone)
        .task {
            for i in 1...4 {
                withAnimation(.easeOut(duration: 0.6)) { shown = i }
                try? await Task.sleep(for: .milliseconds(420))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to continue")
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: .now)
        return h < 5 ? "Still up?" : h < 12 ? "Good morning." : h < 18 ? "Good afternoon." : "Good evening."
    }

    /// One line, from what this phone knows, most specific first.
    private var personalLine: String {
        if let y = passport.guess(day: store.dayNumber() - 1), y.over {
            return y.solved
                ? "Yesterday you got the guess in \(["one", "two", "three"][y.tries.count - 1])."
                : "Yesterday’s guess got away. Today’s is new."
        }
        if let a = store.onThisDay().first {
            return "\(Calendar.current.component(.year, from: .now) - a.year) years ago today: \(a.title)."
        }
        switch passport.stamps.count {
        case 0: return "Your first trip starts here."
        case 1: return "You’ve been to one place so far."
        case let n: return "You’ve been to \(n) places so far."
        }
    }
}
