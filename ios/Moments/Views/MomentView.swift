import SwiftUI
import MapKit

/// One moment: title, place and year, the still (or scoreboard and photo),
/// the song, the read, the place on its map, and the facts.
struct MomentView: View {
    let moment: Moment

    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var arrived = false
    @State private var stamped = 0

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
                place
                fields
                if !(moment.read?.isEmpty == false), let thesis = moment.locationThesis {
                    Text(thesis).font(.mono(15)).lineSpacing(5)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 48)
        }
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
        .sensoryFeedback(.success, trigger: stamped)
        .onAppear {
            // Opening a moment stamps it into the passport; the first time, you feel it.
            if passport.stamp(moment.id) { stamped += 1 }
            withAnimation { arrived = true }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow(moment.kind.label)
                Spacer()
                Eyebrow((moment.draft == true ? "Draft · " : "") + moment.categoryLabel, color: Theme.color(for: moment.kind))
            }
            Text(moment.title.uppercased())
                .font(.mono(30, bold: true, relativeTo: .largeTitle))
                .fixedSize(horizontal: false, vertical: true)
            WhereLine(moment: moment)
        }
        .padding(.top, 8)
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
            }
        } else {
            VStack(alignment: .leading, spacing: 20) {
                if let board = moment.event?.board {
                    Scoreboard(board: board, color: Theme.color(for: moment.kind))
                }
                if let url = store.photoURL(moment.id), let photo = store.content.photos[moment.id] {
                    let ratio = min(1.9, max(0.8, photo.width / photo.height))
                    Framed(url: url, aspect: ratio, imageSize: CGSize(width: photo.width, height: photo.height), focus: focusPoint(photo.focus)) {
                        PhotoCredit(photo: photo)
                    }
                    .modifier(Arrive(on: arrived, step: 1, reduce: reduceMotion))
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
            Eyebrow("The place")
            CityMapView(momentId: moment.id)
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(moment.place.label(" | ")).font(.mono(15, bold: true))
                    Text(moment.place.coordsLabel).font(.mono(12)).foregroundStyle(Theme.inkMute)
                }
                Spacer()
                Text(String(moment.year))
                    .font(.mono(40, bold: true, relativeTo: .largeTitle))
                    .contentTransition(.numericText(value: Double(moment.year)))
            }
            StandHere(coordinate: moment.place.coordinate)
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(moment.fields, id: \.label) { row in
                HStack(alignment: .firstTextBaseline) {
                    Eyebrow(row.label)
                    Spacer(minLength: 16)
                    Text(row.value)
                        .font(.mono(14))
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

/// Fades and lifts parts of the page in, one after another, when a moment opens.
struct Arrive: ViewModifier {
    let on: Bool
    let step: Int
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduce ? 0 : 10)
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
