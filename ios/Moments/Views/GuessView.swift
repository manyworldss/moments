import SwiftUI

/// Guess the moment: today's map with no names, and the year. Pick the city
/// from six. Each wrong guess gives a clue. Three tries, once a day, the same
/// for everyone (and the same as on the web), with a result to share that
/// doesn't spoil it.
struct GuessView: View {
    var onSeeMoment: (Moment) -> Void

    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @State private var rec: GuessRecord?
    @State private var feedback = 0
    @State private var lastRight = false

    var body: some View {
        if let m = store.todaysMoment() {
            content(m)
        }
    }

    private func content(_ m: Moment) -> some View {
        let day = store.dayNumber()
        let rec = self.rec ?? passport.guess(day: day) ?? GuessRecord(id: m.id, tries: [], solved: false)
        let right = store.placeName(m)
        let wrong = rec.tries.filter { $0 != right }.count
        let over = rec.over
        let clues = [
            "It’s a \(m.kind.label.lowercased()) moment. The famous places on the map now have names.",
            "It’s in \(m.place.country). The map has pulled back to show the towns around it.",
        ]

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Eyebrow("Today’s guess")
                    Spacer()
                    Eyebrow("\(min(rec.tries.count + (over ? 0 : 1), GuessRecord.maxTries)) of \(GuessRecord.maxTries)")
                        .contentTransition(.numericText())
                }
                Text(over ? (rec.solved ? "You got it." : "Not this time.") : "Where is this?")
                    .font(.mono(36, bold: true, relativeTo: .largeTitle))
                    .textCase(.uppercase)
                    .contentTransition(.opacity)

                YearRoll(year: m.year, size: 40)

                CityMapView(
                    momentId: m.id,
                    detail: over ? .full : wrong == 0 ? .bare : wrong == 1 ? .landmarks : .wide,
                    hide: hiddenWords(m)
                )
                .id(over ? 99 : wrong) // a new clue redraws the map (and replays the pull-back)

                if !over, wrong > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(clues.prefix(wrong), id: \.self) { c in
                            Text("\(Text("Clue · ").foregroundStyle(Theme.red).bold())\(c)")
                                .font(.mono(14))
                                .lineSpacing(4)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(store.guessOptions(m), id: \.self) { p in
                        option(p, rec: rec, right: right, day: day, moment: m)
                    }
                }

                if over {
                    result(m, rec: rec, right: right, day: day)
                } else {
                    Button("Skip and see the moment →") { onSeeMoment(m) }
                        .font(.mono(13, bold: true))
                        .foregroundStyle(Theme.inkMute)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 40)
            .animation(.smooth, value: rec)
        }
        .paper()
        .navigationTitle("Moments #\(day)")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(trigger: feedback) { _, _ in lastRight ? .success : .error }
        #if DEBUG
        .task { await autoplay() }
        #endif
    }

    private func option(_ p: String, rec: GuessRecord, right: String, day: Int, moment: Moment) -> some View {
        let tried = rec.tries.contains(p)
        let isRight = p == right && rec.over
        return Button {
            choose(p, rec: rec, right: right, day: day)
        } label: {
            Text(p.uppercased())
                .font(.mono(14, bold: true))
                .tracking(1)
                .multilineTextAlignment(.center)
                .strikethrough(tried && !isRight)
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 8)
                .foregroundStyle(isRight ? Theme.paper : tried ? Theme.inkMute : Theme.ink)
                .background(isRight ? Theme.red : .clear, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isRight ? Theme.red : tried ? Theme.line : Theme.ink, lineWidth: 1.5))
                .opacity(rec.over && !isRight && !tried ? 0.45 : 1)
                .scaleEffect(tried && !isRight ? 0.97 : 1)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!rec.over && !tried) // not .disabled, which would grey out the right answer
        .accessibilityLabel(isRight ? "\(p), right" : tried ? "\(p), wrong" : p)
    }

    private func choose(_ p: String, rec: GuessRecord, right: String, day: Int) {
        guard !rec.over, !rec.tries.contains(p) else { return }
        var next = rec
        next.tries.append(p)
        next.solved = p == right
        self.rec = next
        passport.saveGuess(day: day, next)
        lastRight = next.solved
        feedback += 1
    }

    #if DEBUG
    /// -autoplay YES: plays today's guess by itself, wrong answers first (for
    /// shaking out crashes in the simulator).
    private func autoplay() async {
        guard UserDefaults.standard.bool(forKey: "autoplay"), let m = store.todaysMoment() else { return }
        let day = store.dayNumber(), right = store.placeName(m)
        let order = store.guessOptions(m).filter { $0 != right } + [right]
        for p in order {
            try? await Task.sleep(for: .seconds(1.6))
            let rec = self.rec ?? passport.guess(day: day) ?? GuessRecord(id: m.id, tries: [], solved: false)
            if rec.over { break }
            choose(p, rec: rec, right: right, day: day)
        }
        print("AUTOPLAY guess done")
    }
    #endif

    private func result(_ m: Moment, rec: GuessRecord, right: String, day: Int) -> some View {
        let count = ["one", "two", "three"][max(0, min(2, rec.tries.count - 1))]
        return VStack(alignment: .leading, spacing: 16) {
            Text("\(rec.solved ? "\(right), in \(count)." : "It was \(right).") A new one tomorrow.")
                .font(.mono(16))
            HStack(spacing: 8) {
                ForEach(rec.tries.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(rec.solved && i == rec.tries.count - 1 ? Theme.red : Theme.ink.opacity(0.85))
                        .frame(width: 26, height: 26)
                }
            }
            .accessibilityHidden(true)
            HStack(spacing: 10) {
                ShareLink(item: store.shareText(day: day, rec)) {
                    Text("Share result").pill()
                }
                Button { onSeeMoment(m) } label: {
                    Text("See the moment").pill(filled: true)
                }
            }
            .buttonStyle(.plain)
            ReminderOffer()
                .padding(.top, 8)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

extension Text {
    /// The web's pill button: outlined, or filled in ink.
    func pill(filled: Bool = false) -> some View {
        self.font(.mono(13, bold: true))
            .tracking(1)
            .textCase(.uppercase)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .background(filled ? Theme.ink : .clear, in: .capsule)
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
            .contentShape(.capsule)
    }
}
