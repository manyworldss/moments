import SwiftUI

/// The home screen: today's highlighted moment, then today's film, sport and
/// music. Cards grow into the moment they open (zoom transition).
struct TodayView: View {
    @Environment(ContentStore.self) private var store
    @Namespace private var zoom
    @State private var path: [Moment] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let highlight = store.todaysMoment() {
                        feature(highlight)
                    }
                    Eyebrow("Choose film, sport or music")
                        .padding(.top, 8)
                    ForEach(Kind.allCases) { kind in
                        if let m = store.dayPick(store.list(kind)) {
                            door(kind, m)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 40)
            }
            .paper()
            .navigationTitle(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Moment.self) { m in
                MomentView(moment: m)
                    .navigationTransition(.zoom(sourceID: m.id, in: zoom))
            }
        }
    }

    private func feature(_ m: Moment) -> some View {
        NavigationLink(value: m) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Eyebrow("Today's moment")
                    Spacer()
                    Eyebrow("Moments #\(store.dayNumber())")
                }
                CityMapView(momentId: m.id)
                VStack(alignment: .leading, spacing: 8) {
                    Text(m.title.uppercased())
                        .font(.mono(26, bold: true, relativeTo: .title))
                        .multilineTextAlignment(.leading)
                    WhereLine(moment: m)
                    if let thesis = m.locationThesis {
                        Text(thesis)
                            .font(.mono(14, relativeTo: .body))
                            .foregroundStyle(Theme.inkMute)
                            .lineSpacing(4)
                            .multilineTextAlignment(.leading)
                            .lineLimit(4)
                    }
                    Text("View moment →")
                        .font(.mono(13, bold: true, relativeTo: .callout))
                        .foregroundStyle(Theme.red)
                        .padding(.top, 4)
                }
            }
            .padding(.top, 8)
            .contentShape(.rect)
            .matchedTransitionSource(id: m.id, in: zoom)
        }
        .buttonStyle(.plain)
    }

    private func door(_ kind: Kind, _ m: Moment) -> some View {
        NavigationLink(value: m) {
            HStack(spacing: 16) {
                Rectangle()
                    .fill(Theme.color(for: kind))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(kind.label, color: Theme.color(for: kind))
                    Text(m.title)
                        .font(.mono(17, bold: true, relativeTo: .headline))
                        .multilineTextAlignment(.leading)
                    Text("\(m.place.cityName.isEmpty ? m.place.country : m.place.cityName) / \(String(m.year))")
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
            .matchedTransitionSource(id: m.id, in: zoom)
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
        }
    }
}
