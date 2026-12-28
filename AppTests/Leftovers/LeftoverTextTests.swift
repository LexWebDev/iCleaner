import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct LeftoverTextTests {
    @Test(arguments: [
        ("/Users/me/Library/Caches/com.figma.Desktop/", "Caches/com.figma.Desktop"),
        ("/Users/me/.config/zed", "~/.config/zed"),
        ("/Library/LaunchDaemons/com.docker.socket.plist", "/Library/LaunchDaemons/com.docker.socket.plist"),
        ("/Users/me2/Library/Caches/x", "/Users/me2/Library/Caches/x"),
    ])
    func shortensPaths(path: String, expected: String) {
        #expect(LeftoverText.path(of: URL(filePath: path), home: URL(filePath: "/Users/me")) == expected)
    }

    @Test func namesAppsThatShareTheFile() {
        let leftover = Leftover(
            url: URL(filePath: "/x"), certainty: .shared, reason: .nestedIdentifier, sharedWith: ["Google Drive"],
            mayContainDocuments: true)

        let sentences = LeftoverText.details(of: leftover).components(separatedBy: ". ")

        #expect(sentences.count == 3)
        #expect(sentences[1].contains("Google Drive"))
    }

    @Test func namesFoldersThatCouldNotBeRead() throws {
        let library = URL.homeDirectory.appending(path: "Library")
        let folders = [library.appending(path: "Containers"), URL(filePath: "/Library/Logs")]

        let note = try #require(LeftoverText.unreadable(folders))

        #expect(note.contains(folders.map { LeftoverText.path(of: $0) }.formatted(.list(type: .and))))
        #expect(LeftoverText.unreadable([]) == nil)
    }
}
