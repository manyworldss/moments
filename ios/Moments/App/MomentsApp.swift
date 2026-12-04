import SwiftUI

@main
struct MomentsApp: App {
    @State private var store = ContentStore()
    @State private var passport = Passport()
    @State private var router = Router()
    @State private var reminders = Reminders()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(passport)
                .environment(router)
                .environment(reminders)
                .preferredColorScheme(.dark)
                .task {
                    reminders.onOpen = { router.open($0) }
                    await updateOutside()
                    await store.refresh()
                    await updateOutside()
                }
                // A guess played, or a new day: the widget and the reminders follow.
                .onChange(of: passport.guesses) { _, _ in
                    Task { await updateOutside() }
                }
                .onChange(of: phase) { _, p in
                    if p == .active { Task { await updateOutside() } }
                }
                .onOpenURL { router.open($0) }
        }
    }
}

extension MomentsApp {
    /// What lives outside the app: the widget's feed (and map pictures, which
    /// the reminders attach), then the week's reminders.
    func updateOutside() async {
        await WidgetPublisher.publish(store: store, passport: passport)
        await reminders.schedule(store: store, passport: passport)
    }
}

/// Which tab is showing and what's open on Today, so a widget tap
/// (takeatrip://guess, takeatrip://moment/<id>) can go straight there.
@Observable
final class Router {
    // -tab 1 opens the map, 2 the passport (for checking screens in the simulator).
    var tab = UserDefaults.standard.integer(forKey: "tab")
    var today: [Route] = []

    func open(_ url: URL) {
        guard url.scheme == "takeatrip" else { return }
        tab = 0
        switch url.host() {
        case "guess": today = [.guess]
        case "moment": today = [.moment(url.lastPathComponent)]
        default: today = []
        }
    }
}

struct RootView: View {
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "widgets") {
            WidgetGallery()
        } else {
            tabs
        }
        #else
        tabs
        #endif
    }

    private var tabs: some View {
        @Bindable var router = router
        return TabView(selection: $router.tab) {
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
