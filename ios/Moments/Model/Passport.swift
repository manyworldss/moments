import Foundation
import Observation

/// Everything this phone keeps: the passport stamps, saved moments, notes,
/// guesses, and which openings have already played today. Nothing leaves the
/// phone; iCloud sync comes in a later build.
@Observable
final class Passport {
    /// id → the day it was first opened, YYYY-MM-DD.
    private(set) var stamps: [String: String] = [:]
    private(set) var saved: [String] = []
    private(set) var notes: [String: Note] = [:]
    /// day number → that day's guess.
    private(set) var guesses: [Int: GuessRecord] = [:]
    var welcomed: Bool { didSet { defaults.set(welcomed, forKey: "welcomed") } }

    struct Note: Codable {
        var text: String
        var updated: Date
    }

    private let defaults = UserDefaults.standard

    init() {
        stamps = (defaults.dictionary(forKey: "passport") as? [String: String]) ?? [:]
        saved = defaults.stringArray(forKey: "saved") ?? []
        notes = Self.load("notes") ?? [:]
        guesses = Self.load("guesses") ?? [:]
        welcomed = defaults.bool(forKey: "welcomed")
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func store(_ value: some Encodable, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    /// Today on the phone's own calendar, YYYY-MM-DD (not UTC, so a late-night
    /// stamp lands on the right day).
    static var today: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    // MARK: Stamps and saved

    /// Stamps a moment the first time it's opened. Returns true if it's new.
    @discardableResult
    func stamp(_ id: String) -> Bool {
        guard stamps[id] == nil else { return false }
        stamps[id] = Self.today
        defaults.set(stamps, forKey: "passport")
        return true
    }

    func isSaved(_ id: String) -> Bool { saved.contains(id) }

    func toggleSave(_ id: String) {
        if let i = saved.firstIndex(of: id) { saved.remove(at: i) } else { saved.insert(id, at: 0) }
        defaults.set(saved, forKey: "saved")
    }

    // MARK: Notes

    func note(_ id: String) -> String { notes[id]?.text ?? "" }

    func writeNote(_ id: String, _ text: String) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            notes[id] = nil
        } else {
            notes[id] = Note(text: text, updated: .now)
        }
        store(notes, "notes")
    }

    // MARK: Guesses

    func guess(day: Int) -> GuessRecord? { guesses[day] }

    func saveGuess(day: Int, _ rec: GuessRecord) {
        guesses[day] = rec
        store(guesses, "guesses")
    }

    // MARK: Openings that play once a day

    /// True the first time it's asked for this key today (the morning greeting,
    /// a moment's arrival board). Never with Reduce Motion.
    func firstToday(_ key: String, reduceMotion: Bool) -> Bool {
        guard !reduceMotion else { return false }
        var played = (defaults.dictionary(forKey: "played") as? [String: String]) ?? [:]
        guard played[key] != Self.today else { return false }
        played[key] = Self.today
        defaults.set(played, forKey: "played")
        return true
    }
}
