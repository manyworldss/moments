import SwiftUI

@main
struct MomentsApp: App {
    @State private var store = ContentStore()
    @State private var passport = Passport()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(passport)
                .preferredColorScheme(.dark)
                .task { await store.refresh() }
        }
    }
}

struct RootView: View {
    @Environment(Passport.self) private var passport

    var body: some View {
        TabView {
            Tab("Today", systemImage: "smallcircle.filled.circle") {
                TodayView()
            }
            Tab("Map", systemImage: "globe") {
                WorldMapView()
            }
            Tab("Passport", systemImage: "book.closed") {
                PassportView()
            }
            .badge(passport.stamps.count)
        }
        .tint(Theme.ink)
    }
}
