import SwiftUI

/// The moments this phone has opened, as stamps, and the ones you saved.
struct PassportView: View {
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Namespace private var zoom

    private var stamped: [(Moment, String)] {
        passport.stamps
            .compactMap { id, day in store.byId[id].map { ($0, day) } }
            .sorted { $0.1 > $1.1 }
    }

    private var saved: [Moment] { passport.saved.compactMap { store.byId[$0] } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Text("\(stamped.count) of \(store.schedule.count) moments visited")
                        .font(.mono(13))
                        .foregroundStyle(Theme.inkMute)
                        .contentTransition(.numericText())

                    if stamped.isEmpty {
                        Text("Open a moment and it’s stamped here.")
                            .font(.mono(15))
                            .foregroundStyle(Theme.inkMute)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(stamped, id: \.0.id) { m, day in
                                NavigationLink(value: m) { StampCard(moment: m, day: day) }
                                    .buttonStyle(.plain)
                                    .matchedTransitionSource(id: m.id, in: zoom)
                            }
                        }
                    }

                    if !saved.isEmpty {
                        Eyebrow("Saved")
                        ForEach(saved) { m in
                            NavigationLink(value: m) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(m.title).font(.mono(15, bold: true))
                                        WhereLine(moment: m)
                                    }
                                    Spacer()
                                    Image(systemName: "heart.fill").foregroundStyle(Theme.red)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .paper()
            .navigationTitle("Passport")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Moment.self) { m in
                MomentView(moment: m).navigationTransition(.zoom(sourceID: m.id, in: zoom))
            }
        }
    }
}

private struct StampCard: View {
    let moment: Moment
    let day: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(moment.kind.label, color: Theme.color(for: moment.kind))
            Text(moment.title)
                .font(.mono(14, bold: true))
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            Text("\(moment.place.cityName.isEmpty ? moment.place.country : moment.place.cityName) / \(String(moment.year))")
                .font(.mono(11))
                .foregroundStyle(Theme.inkMute)
                .lineLimit(1)
            Text(formatDay(day))
                .font(.mono(10, bold: true))
                .foregroundStyle(Theme.red)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }
}
