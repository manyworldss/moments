import SwiftUI

/// Every moment you open stamps its city and year here, on this phone only.
/// Pages fill up as a record of where (and when) you've been.
struct PassportView: View {
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Namespace private var zoom
    @State private var path: [Route] = []
    @State private var tab = Section.stamps

    enum Section { case stamps, saved, notes }

    var body: some View {
        let done = store.schedule.filter { passport.stamps[$0.id] != nil }
        let saved = passport.saved.compactMap { store.byId[$0] }
        let notes = passport.notes.sorted { $0.value.updated > $1.value.updated }.compactMap { id, n in store.byId[id].map { ($0, n.text) } }

        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("\(done.count) \(done.count == 1 ? "PLACE" : "PLACES")\nVISITED.")
                            .font(.mono(36, bold: true, relativeTo: .largeTitle))
                            .contentTransition(.numericText())
                        Text("Each moment you open adds a stamp with its city and year. Your passport is saved on this phone only.")
                            .font(.mono(14))
                            .foregroundStyle(Theme.inkMute)
                            .lineSpacing(4)
                    }

                    Picker("Show", selection: $tab.animation(.smooth)) {
                        Text("Stamps · \(done.count)").tag(Section.stamps)
                        Text("Saved · \(saved.count)").tag(Section.saved)
                        Text("Notes · \(notes.count)").tag(Section.notes)
                    }
                    .pickerStyle(.segmented)

                    switch tab {
                    case .stamps: stamps(done: done)
                    case .saved: savedList(saved)
                    case .notes: notesList(notes)
                    }

                    ReminderSettings()
                        .padding(.top, 12)

                    Text("Film data and images from TMDB. This product uses the TMDB API but is not endorsed or certified by TMDB. City maps © OpenStreetMap contributors. Song previews from Apple Music and Deezer. Sport photos from Wikimedia Commons.")
                        .font(.mono(10))
                        .foregroundStyle(Theme.inkMute)
                        .lineSpacing(3)
                        .padding(.top, 12)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .paper()
            .navigationTitle("Passport")
            .navigationBarTitleDisplayMode(.inline)
            .routes($path, zoom: zoom)
        }
    }

    private func stamps(done: [Moment]) -> some View {
        let left = store.schedule.count - done.count
        return VStack(alignment: .leading, spacing: 20) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                ForEach(store.schedule) { m in
                    if let day = passport.stamps[m.id] {
                        NavigationLink(value: Route.moment(m.id)) {
                            Stamp(moment: m, day: day, city: store.placeName(m))
                        }
                        .buttonStyle(.plain)
                        .zoomSource(m.id, in: zoom)
                    } else {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(Text("?").font(.mono(34, bold: true)).foregroundStyle(Theme.line))
                            .accessibilityHidden(true)
                    }
                }
            }
            if left > 0 {
                Text("\(left) left to visit").font(.mono(11, bold: true)).tracking(1.5).foregroundStyle(Theme.inkMute)
            }
        }
    }

    @ViewBuilder private func savedList(_ saved: [Moment]) -> some View {
        if saved.isEmpty {
            Text("Nothing saved yet. Tap the heart on a moment and it will show up here, saved on this phone only.")
                .font(.mono(14)).foregroundStyle(Theme.inkMute).lineSpacing(4)
        } else {
            VStack(spacing: 0) {
                ForEach(saved) { m in
                    row(m, sub: "\(m.place.label()) / \(String(m.year))")
                }
            }
        }
    }

    @ViewBuilder private func notesList(_ notes: [(Moment, String)]) -> some View {
        if notes.isEmpty {
            Text("No notes yet. Under each moment there’s a “Where were you?” box. What you write there shows up here, on this phone only.")
                .font(.mono(14)).foregroundStyle(Theme.inkMute).lineSpacing(4)
        } else {
            VStack(spacing: 0) {
                ForEach(notes, id: \.0.id) { m, text in
                    row(m, sub: text)
                }
            }
        }
    }

    private func row(_ m: Moment, sub: String) -> some View {
        NavigationLink(value: Route.moment(m.id)) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow(m.kind.label, color: Theme.color(for: m.kind))
                    Text(m.title).font(.mono(15, bold: true))
                    Text(sub).font(.mono(12)).foregroundStyle(Theme.inkMute).lineLimit(2)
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

/// A passport stamp: square for film, round for sport, rounded for music,
/// in a double line, tilted a little as if pressed by hand.
struct Stamp: View {
    let moment: Moment
    let day: String
    let city: String

    var body: some View {
        let color = Theme.color(for: moment.kind)
        let tilt = Double(moment.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 11 - 5)
        VStack(spacing: 5) {
            Text(moment.kind.label.uppercased()).font(.mono(9, bold: true)).tracking(2)
            Text(city.uppercased()).font(.mono(13, bold: true)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
            Text(String(moment.year)).font(.mono(30, bold: true))
            Text(moment.title.uppercased()).font(.mono(8, bold: true)).tracking(0.8).foregroundStyle(Theme.inkMute)
                .multilineTextAlignment(.center).lineLimit(2)
            Text(formatDay(day).uppercased()).font(.mono(9, bold: true)).tracking(1.2)
                .padding(.top, 4)
                .overlay(alignment: .top) { color.frame(height: 1) }
        }
        .foregroundStyle(color)
        .padding(moment.kind == .sport ? 20 : 14)
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .background { border(color) }
        .rotationEffect(.degrees(tilt))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(moment.title), \(city) \(String(moment.year)). Visited \(formatDay(day)).")
    }

    /// The double line: two strokes, the inner one inset.
    @ViewBuilder private func border(_ color: Color) -> some View {
        if moment.kind == .sport {
            Circle().strokeBorder(color, lineWidth: 1.5)
                .overlay(Circle().strokeBorder(color, lineWidth: 1.5).padding(4))
        } else {
            let r: CGFloat = moment.kind == .music ? 14 : 3
            RoundedRectangle(cornerRadius: r).strokeBorder(color, lineWidth: 1.5)
                .overlay(RoundedRectangle(cornerRadius: max(1, r - 4)).strokeBorder(color, lineWidth: 1.5).padding(4))
        }
    }
}
