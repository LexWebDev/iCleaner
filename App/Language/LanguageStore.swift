import Foundation
import Observation

enum AppLanguage: String, CaseIterable {
    case system
    case ukrainian = "uk"
    case russian = "ru"
    case english = "en"
}

@Observable
final class LanguageStore {
    static let storageKey = "AppleLanguages"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let languageAtLaunch: AppLanguage

    var selected: AppLanguage {
        didSet { save() }
    }

    var needsRestart: Bool { selected != languageAtLaunch }

    init(defaults: UserDefaults = .standard, domain: String? = Bundle.main.bundleIdentifier) {
        self.defaults = defaults

        // `defaults` alone would answer with the languages of the whole system.
        let ownSettings = domain.flatMap(defaults.persistentDomain(forName:))
        let code = (ownSettings?[Self.storageKey] as? [String])?.first?.prefix(2)
        let saved = code.flatMap { AppLanguage(rawValue: String($0)) } ?? .system

        languageAtLaunch = saved
        selected = saved
    }

    private func save() {
        if selected == .system {
            defaults.removeObject(forKey: Self.storageKey)
        } else {
            defaults.set([selected.rawValue], forKey: Self.storageKey)
        }
    }
}
