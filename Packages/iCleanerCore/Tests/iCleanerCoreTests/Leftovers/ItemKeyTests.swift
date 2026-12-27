import Testing

@testable import iCleanerCore

struct ItemKeyTests {
    @Test(arguments: [
        ("com.figma.Desktop.plist", "com.figma.desktop"),
        ("com.figma.Desktop.savedState", "com.figma.desktop"),
        ("com.figma.Desktop.binarycookies", "com.figma.desktop"),
        ("Figma_2FD6ACC5-1DB7-57F3-BC27-79AED949D5EC.plist", "figma"),
        (".figma", "figma"),
        ("Visual Studio Code", "visual studio code"),
        ("mcp-server-Figma Dev Mode.log", "mcp-server-figma dev mode.log"),
    ])
    func normalizesNames(fileName: String, expectedName: String) {
        #expect(ItemKey(fileName: fileName).name == expectedName)
    }

    @Test(arguments: [
        ("6N38VWS5BX.ru.keepcoder.Telegram.FocusIntents", "ru.keepcoder.telegram.focusintents"),
        ("group.com.docker", "com.docker"),
        ("EQHXZ8M8AV.group.com.google.drivefs", "com.google.drivefs"),
        ("com.figma.Desktop", "com.figma.desktop"),
    ])
    func stripsTeamAndGroupPrefixes(fileName: String, expectedIdentifier: String) {
        #expect(ItemKey(fileName: fileName).identifier == expectedIdentifier)
    }

    @Test func normalizesThousandsOfNamesQuickly() {
        let names = (1...20_000).map { "com.example.app\($0).helper.plist" }
        let duration = ContinuousClock().measure {
            for name in names {
                _ = ItemKey(fileName: name)
            }
        }

        #expect(duration < .seconds(1))
    }

    @Test func treatsComposedAndDecomposedLettersAlike() {
        let composed = "Мой Редактор"
        let decomposed = composed.decomposedStringWithCanonicalMapping

        #expect(Array(composed.utf8) != Array(decomposed.utf8))
        #expect(Array(ItemKey(fileName: decomposed).name.utf8) == Array(ItemKey(fileName: composed).name.utf8))
    }
}
