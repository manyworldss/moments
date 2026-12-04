import SwiftUI
import UserNotifications

/// The morning reminder: one notification a day with the day's guess (the
/// map with no names, the number and the year; never the place). Scheduled
/// on the phone a week ahead, so no server is needed. Off until you ask for it.
@Observable
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    private let defaults = UserDefaults.standard
    private let center = UNUserNotificationCenter.current()

    var enabled: Bool { didSet { defaults.set(enabled, forKey: "reminders") } }
    /// Minutes after midnight; 8:00 unless changed.
    var time: Int { didSet { defaults.set(time, forKey: "reminderTime") } }
    /// The offer after the first guess has been answered, yes or no.
    var asked: Bool { didSet { defaults.set(asked, forKey: "reminderAsked") } }
    /// Notifications were turned off for the app in Settings.
    private(set) var blocked = false

    /// Where a tapped notification should go (set by the app).
    var onOpen: ((URL) -> Void)?

    override init() {
        enabled = defaults.bool(forKey: "reminders")
        time = defaults.object(forKey: "reminderTime") as? Int ?? 8 * 60
        asked = defaults.bool(forKey: "reminderAsked")
        super.init()
        center.delegate = self
    }

    var timeLabel: String {
        let d = Calendar.current.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: .now)!
        return d.formatted(date: .omitted, time: .shortened)
    }

    /// Asks iOS for permission (only the first time does it show a prompt).
    func turnOn() async -> Bool {
        asked = true
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        blocked = !granted
        enabled = granted
        return granted
    }

    func turnOff() {
        asked = true
        enabled = false
        center.removeAllPendingNotificationRequests()
    }

    func checkBlocked() async {
        blocked = await center.notificationSettings().authorizationStatus == .denied
    }

    /// Replaces the scheduled reminders with the next week's. Skips today if
    /// it's already played or the time has passed.
    func schedule(store: ContentStore, passport: Passport) async {
        center.removeAllPendingNotificationRequests()
        guard enabled else { return }
        let cal = Calendar.current
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: .now),
                  let at = cal.date(bySettingHour: time / 60, minute: time % 60, second: 0, of: day),
                  at > .now,
                  let m = store.todaysMoment(day) else { continue }
            let number = store.dayNumber(day)
            if passport.guess(day: number)?.over == true { continue }

            let content = UNMutableNotificationContent()
            content.title = "Moments #\(number)"
            content.body = "Where is this? A map with no names, from \(m.year). Three tries."
            content.sound = .default
            content.userInfo = ["link": "takeatrip://guess"]
            content.threadIdentifier = "daily"
            if let attachment = mapAttachment(m.id, number: number) { content.attachments = [attachment] }

            let when = cal.dateComponents([.year, .month, .day, .hour, .minute], from: at)
            let request = UNNotificationRequest(
                identifier: "daily-\(number)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            )
            try? await center.add(request)
        }
    }

    /// The widget's map picture (already drawn, no names). iOS moves an
    /// attachment's file, so it gets its own copy.
    private func mapAttachment(_ id: String, number: Int) -> UNNotificationAttachment? {
        guard let source = WidgetFeed.mapURL(id), FileManager.default.fileExists(atPath: source.path()) else { return nil }
        let copy = URL.temporaryDirectory.appending(path: "reminder-\(number).png")
        try? FileManager.default.removeItem(at: copy)
        guard (try? FileManager.default.copyItem(at: source, to: copy)) != nil else { return nil }
        return try? UNNotificationAttachment(identifier: "map", url: copy)
    }

    // MARK: UNUserNotificationCenterDelegate

    /// A tap opens today's guess.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["link"] as? String, let url = URL(string: link) else { return }
        await MainActor.run { onOpen?(url) }
    }

    /// Shown even while the app is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// The on/off switch and the time, for the passport.
struct ReminderSettings: View {
    @Environment(Reminders.self) private var reminders
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport

    var body: some View {
        @Bindable var reminders = reminders
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Morning guess")
            Toggle(isOn: Binding(get: { reminders.enabled }, set: { on in
                Task {
                    if on { _ = await reminders.turnOn() } else { reminders.turnOff() }
                    await reminders.schedule(store: store, passport: passport)
                }
            })) {
                Text("A notification with the day’s map, no names").font(.mono(13))
            }
            .tint(Theme.red)
            if reminders.enabled {
                DatePicker("Time", selection: Binding(
                    get: { Calendar.current.date(bySettingHour: reminders.time / 60, minute: reminders.time % 60, second: 0, of: .now)! },
                    set: { d in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                        reminders.time = c.hour! * 60 + c.minute!
                        Task { await reminders.schedule(store: store, passport: passport) }
                    }
                ), displayedComponents: .hourAndMinute)
                .font(.mono(13))
            }
            if reminders.blocked {
                Text("Notifications are off for Take a Trip in Settings.")
                    .font(.mono(11))
                    .foregroundStyle(Theme.inkMute)
            }
        }
        .padding(16)
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
        .task { await reminders.checkBlocked() }
    }
}

/// The offer after the first guess: a reminder makes sense once you've played one.
struct ReminderOffer: View {
    @Environment(Reminders.self) private var reminders
    @Environment(ContentStore.self) private var store
    @Environment(Passport.self) private var passport

    var body: some View {
        if !reminders.asked && !reminders.enabled {
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow("Tomorrow’s guess", color: Theme.red)
                Text("Want a nudge each morning with the new map? It never shows the answer.")
                    .font(.mono(14))
                    .lineSpacing(4)
                HStack(spacing: 10) {
                    Button {
                        Task {
                            _ = await reminders.turnOn()
                            await reminders.schedule(store: store, passport: passport)
                        }
                    } label: {
                        Text("Remind me at \(reminders.timeLabel)").pill(filled: true)
                    }
                    Button { withAnimation(.smooth) { reminders.turnOff() } } label: {
                        Text("Not now").pill()
                    }
                    .frame(width: 130)
                }
                .buttonStyle(.plain)
                Text("You can change the time or turn it off in your passport.")
                    .font(.mono(11))
                    .foregroundStyle(Theme.inkMute)
            }
            .padding(16)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.line, lineWidth: 1))
            .transition(.opacity)
        }
    }
}
