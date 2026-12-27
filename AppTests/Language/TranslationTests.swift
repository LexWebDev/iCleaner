import Foundation
import Testing

@testable import iCleaner

@MainActor
struct TranslationTests {
    private nonisolated static let languages = ["uk", "ru", "en"]

    private func texts(_ language: String, table: String = "Localizable") throws -> [String: String] {
        let url = try #require(
            Bundle.main.url(
                forResource: table, withExtension: "strings", subdirectory: nil, localization: language))
        let data = try Data(contentsOf: url)

        return try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    @Test func everyTextHasEveryLanguage() throws {
        let russian = try texts("ru")
        #expect(russian.count > 100)

        for language in Self.languages {
            let translated = try texts(language)
            #expect(Set(translated.keys) == Set(russian.keys), "\(language)")
            #expect(translated.values.allSatisfy { !$0.isEmpty }, "\(language)")
        }
    }

    @Test(arguments: languages)
    func placeholdersAreKept(language: String) throws {
        for (key, text) in try texts(language) {
            #expect(
                text.matches(of: /%(@|lld|%)/).map(\.output.0) == key.matches(of: /%(@|lld|%)/).map(\.output.0),
                "\(key)")
        }
    }

    @Test func otherLanguagesGetUkrainian() {
        let localizations = Bundle.main.localizations
        #expect(Bundle.main.developmentLocalization == "uk")
        #expect(Bundle.preferredLocalizations(from: localizations, forPreferences: ["ru-UA"]).first == "ru")
        #expect(Bundle.preferredLocalizations(from: localizations, forPreferences: ["en-GB"]).first == "en")
    }

    @Test(arguments: languages)
    func finderQuestionIsTranslated(language: String) throws {
        #expect(try texts(language, table: "InfoPlist")["NSAppleEventsUsageDescription"]?.isEmpty == false)
    }
}
