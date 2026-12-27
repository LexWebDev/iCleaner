import Foundation
import Testing

@testable import iCleaner

@MainActor
struct LanguageStoreTests {
    private let suiteName = "LanguageStoreTests-\(UUID().uuidString)"

    private func withStore(saved: [String]? = nil, _ check: (UserDefaults) throws -> Void) throws {
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        if let saved { defaults.set(saved, forKey: LanguageStore.storageKey) }

        try check(defaults)
    }

    @Test func followsTheSystemUntilChosen() throws {
        try withStore { defaults in
            #expect(defaults.stringArray(forKey: LanguageStore.storageKey) != nil)
            #expect(LanguageStore(defaults: defaults, domain: suiteName).selected == .system)
        }
    }

    @Test(arguments: [("uk-UA", AppLanguage.ukrainian), ("ru", .russian), ("en-GB", .english), ("de", .system)])
    func readsTheSavedChoice(code: String, expected: AppLanguage) throws {
        try withStore(saved: [code]) { defaults in
            #expect(LanguageStore(defaults: defaults, domain: suiteName).selected == expected)
        }
    }

    @Test func choiceIsSavedAndNeedsRestart() throws {
        try withStore { defaults in
            let store = LanguageStore(defaults: defaults, domain: suiteName)
            #expect(!store.needsRestart)

            store.selected = .ukrainian
            #expect(store.needsRestart)
            #expect(defaults.persistentDomain(forName: suiteName)?[LanguageStore.storageKey] as? [String] == ["uk"])

            store.selected = .system
            #expect(!store.needsRestart)
            #expect(defaults.persistentDomain(forName: suiteName)?[LanguageStore.storageKey] == nil)
        }
    }
}
