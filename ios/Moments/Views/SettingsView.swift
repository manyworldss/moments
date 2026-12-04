import SwiftUI

/// Light or dark. Dark is the default, as on the web.
enum Appearance: String, CaseIterable {
    case dark, light, system

    var label: String {
        switch self {
        case .dark: "Dark"
        case .light: "Light"
        case .system: "Match phone"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }
}

/// The few things you can change: light or dark, the morning guess, and
/// seeing the welcome again. Plus where the pictures and data come from.
struct SettingsView: View {
    @Environment(Passport.self) private var passport
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = Appearance.dark

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow("Appearance")
                        Picker("Appearance", selection: $appearance.animation(.smooth)) {
                            ForEach(Appearance.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }

                    ReminderSettings()

                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow("Welcome")
                        Button {
                            dismiss()
                            Task {
                                try? await Task.sleep(for: .milliseconds(400))
                                passport.welcomed = false
                            }
                        } label: {
                            Text("Show the welcome again").pill()
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow("About")
                        Text("Your stamps, saved moments, notes and guesses stay on this phone. There’s no account and nothing is sent anywhere.")
                            .font(.mono(13))
                            .lineSpacing(4)
                        Text("Film data and images from TMDB. This product uses the TMDB API but is not endorsed or certified by TMDB. City maps © OpenStreetMap contributors. Song previews from Apple Music and Deezer. Sport photos from Wikimedia Commons.")
                            .font(.mono(10))
                            .foregroundStyle(Theme.inkMute)
                            .lineSpacing(3)
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                            .font(.mono(10))
                            .foregroundStyle(Theme.inkMute)
                    }
                }
                .padding(Theme.gutter)
            }
            .paper()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(appearance.scheme)
    }
}

/// The gear in the top bar that opens settings.
struct SettingsButton: ToolbarContent {
    @Binding var shown: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { shown = true } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Settings")
        }
    }
}
