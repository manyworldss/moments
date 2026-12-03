import Foundation
import Observation

/// What this device has opened (the passport) and kept (saved). Stored on the
/// phone for now; iCloud sync comes in a later build.
@Observable
final class Passport {
    /// id → the day it was first opened, YYYY-MM-DD.
    private(set) var stamps: [String: String] = [:]
    private(set) var saved: [String] = []

    private let defaults = UserDefaults.standard

    init() {
        stamps = (defaults.dictionary(forKey: "passport") as? [String: String]) ?? [:]
        saved = defaults.stringArray(forKey: "saved") ?? []
    }

    /// Stamps a moment the first time it's opened. Returns true if it's new.
    @discardableResult
    func stamp(_ id: String) -> Bool {
        guard stamps[id] == nil else { return false }
        stamps[id] = Date.now.formatted(.iso8601.year().month().day())
        defaults.set(stamps, forKey: "passport")
        return true
    }

    func isSaved(_ id: String) -> Bool { saved.contains(id) }

    func toggleSave(_ id: String) {
        if let i = saved.firstIndex(of: id) { saved.remove(at: i) } else { saved.insert(id, at: 0) }
        defaults.set(saved, forKey: "saved")
    }
}
