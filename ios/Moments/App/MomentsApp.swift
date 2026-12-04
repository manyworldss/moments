import SwiftUI

@main
struct MomentsApp: App {
    @State private var store = ContentStore()
    @State private var passport = Passport()
    @State private var router = Router()
    @State private var reminders = Reminders()
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance") private var appearance = Appearance.dark

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(passport)
                .environment(router)
                .environment(reminders)
                .preferredColorScheme(appearance.scheme)
                .task {
                    reminders.onOpen = { router.open($0) }
                    await updateOutside()
                    await store.refresh()
                    await updateOutside()
                }
                // Coming back (maybe on a new day) and leaving (maybe after a
                // guess): the widget and the reminders follow. Not during a
                // game, so drawing map pictures never competes with playing.
                .onChange(of: phase) { _, p in
                    if p != .inactive { Task { await updateOutside() } }
                }
                // And shortly after a guess, once things have settled (a new
                // guess restarts the wait).
                .task(id: passport.guesses) {
                    guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
                    await updateOutside()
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
    var settings = UserDefaults.standard.bool(forKey: "showSettings") // -showSettings YES, for the simulator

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
    @Environment(Reminders.self) private var reminders

    var body: some View {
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
        .sheet(isPresented: $router.settings) {
            SettingsView()
                .environment(store)
                .environment(passport)
                .environment(reminders)
        }
        .fullScreenCover(isPresented: Binding(get: { !passport.welcomed }, set: { passport.welcomed = !$0 })) {
            WelcomeView { passport.welcomed = true }
                .environment(store)
                .environment(passport)
        }
    }
}
