import Foundation
import Observation

@Observable
final class ThemeStore {
    static let storageKey = "selectedTheme"

    @ObservationIgnored private let defaults: UserDefaults

    var selected: ThemeID {
        didSet { defaults.set(selected.rawValue, forKey: Self.storageKey) }
    }

    var current: Theme { .theme(for: selected) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let savedTheme = defaults.string(forKey: Self.storageKey).flatMap(ThemeID.init(rawValue:))
        selected = savedTheme ?? .deepWater
    }
}
