import Testing

@testable import iCleaner

@MainActor
struct ReleaseNotesTests {
    private let notes = """
        ## en

        - Faster
        - Smaller

        ## uk

        - Швидше
        """

    @Test(arguments: [("uk", "- Швидше"), ("en", "- Faster\n- Smaller"), ("ru", "- Faster\n- Smaller")])
    func showsTheLanguageOrEnglish(language: String, expected: String) {
        #expect(ReleaseNotes.text(from: notes, language: language) == expected)
    }

    @Test func emptyTranslationFallsBackToEnglish() {
        #expect(ReleaseNotes.text(from: "## uk\n\n## en\n- Faster", language: "uk") == "- Faster")
    }

    @Test func plainTextIsShownAsItIs() {
        #expect(ReleaseNotes.text(from: "\nJust text\n", language: "uk") == "Just text")
        #expect(ReleaseNotes.text(from: nil, language: "uk").isEmpty)
    }
}
