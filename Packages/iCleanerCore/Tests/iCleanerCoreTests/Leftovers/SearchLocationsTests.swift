import Foundation
import Testing

@testable import iCleanerCore

struct SearchLocationsTests {
    private let home = URL(filePath: "/Users/me")
    private var locations: SearchLocations {
        SearchLocations(home: home, localLibrary: URL(filePath: "/Library"))
    }

    @Test func looksOnlyInsideLibraryFolders() {
        for location in locations.all {
            let path = location.url.path

            #expect(path.hasPrefix("/Users/me/Library/") || path.hasPrefix("/Library/"))
        }
    }

    @Test func checksExactDotPaths() {
        let paths = locations.exactPaths(for: ["Zed"]).map(\.path)

        #expect(paths == ["/Users/me/.zed", "/Users/me/.config/zed", "/Users/me/.Zed", "/Users/me/.config/Zed"])
    }

    @Test(arguments: ["SSH", "config", "Go", "../Documents", "Foo/../../Documents", ".hidden", ""])
    func ignoresDangerousNames(name: String) {
        #expect(locations.exactPaths(for: [name]).isEmpty)
    }
}
