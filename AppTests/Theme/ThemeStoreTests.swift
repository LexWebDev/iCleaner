import Foundation
import Testing

@testable import iCleaner

@MainActor
struct ThemeStoreTests {
    private let suiteName = "ThemeStoreTests-\(UUID().uuidString)"

    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: suiteName))
    }

    @Test func startsWithDeepWater() throws {
        let store = ThemeStore(defaults: try makeDefaults())

        #expect(store.selected == .deepWater)
        #expect(store.current.id == .deepWater)
    }

    @Test func remembersTheSelectedTheme() throws {
        let defaults = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        ThemeStore(defaults: defaults).selected = .graphite
        let reopenedStore = ThemeStore(defaults: defaults)

        #expect(reopenedStore.selected == .graphite)
        #expect(reopenedStore.current.id == .graphite)
    }

    @Test func unknownSavedThemeFallsBackToDeepWater() throws {
        let defaults = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("plum", forKey: ThemeStore.storageKey)

        #expect(ThemeStore(defaults: defaults).selected == .deepWater)
    }
}
