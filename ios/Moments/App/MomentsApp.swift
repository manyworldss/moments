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
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    // -tab 1 opens the map, 2 the passport (for checking screens in the simulator).
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "smallcircle.filled.circle", value: 0) {
                TodayView()
            }
            Tab("Map", systemImage: "globe", value: 1) {
                WorldMapView()
            }
            Tab("Passport", systemImage: "book.closed", value: 2) {
                PassportView()
            }
            .badge(passport.stamps.count)
        }
        .tint(Theme.ink)
        .fullScreenCover(isPresented: Binding(get: { !passport.welcomed }, set: { passport.welcomed = !$0 })) {
            WelcomeView { passport.welcomed = true }
                .environment(store)
                .environment(passport)
        }
    }
}
