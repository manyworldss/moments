import SwiftUI
import MapKit

/// Every moment on Apple's world map, one dot each in its kind's colour.
struct WorldMapView: View {
    @Environment(ContentStore.self) private var store
    @State private var path: [Moment] = []

    var body: some View {
        NavigationStack(path: $path) {
            Map(initialPosition: .automatic) {
                ForEach(store.schedule) { m in
                    Annotation(m.title, coordinate: m.place.coordinate, anchor: .center) {
                        Button {
                            path.append(m)
                        } label: {
                            Circle()
                                .fill(Theme.color(for: m.kind))
                                .stroke(Theme.paper, lineWidth: 2)
                                .frame(width: 14, height: 14)
                                .padding(10)
                                .contentShape(.circle)
                        }
                        .accessibilityLabel("\(m.title), \(m.place.label()), \(String(m.year))")
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Moment.self) { MomentView(moment: $0) }
        }
    }
}
