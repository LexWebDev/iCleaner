import Foundation
import Testing

@testable import iCleaner

@MainActor
struct InstallLocationTests {
    @Test(arguments: [
        ("/Applications/iCleaner.app", true),
        ("/Applications/Tools/iCleaner.app", true),
        ("/Users/me/Applications/iCleaner.app", true),
        ("/Volumes/iCleaner/iCleaner.app", false),
        ("/Users/me/Downloads/iCleaner.app", false),
        ("/private/var/folders/ab/T/AppTranslocation/1234/d/iCleaner.app", false),
        ("/ApplicationsOld/iCleaner.app", false),
        ("/Users/other/Applications/iCleaner.app", false),
    ])
    func onlyApplicationsFoldersCount(path: String, expected: Bool) {
        let bundleURL = URL(filePath: path, directoryHint: .isDirectory)

        #expect(InstallLocation.isInstalled(bundleURL, home: URL(filePath: "/Users/me")) == expected)
    }
}
