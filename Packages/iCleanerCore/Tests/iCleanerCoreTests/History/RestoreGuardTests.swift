import Foundation
import Testing

@testable import iCleanerCore

struct RestoreGuardTests {
    private let scene: HistoryScene

    init() throws {
        scene = try HistoryScene()
    }

    private func allows(_ original: String, from trashed: String = "Trash/x", app: AppIdentity? = nil) -> Bool {
        let root = scene.mac.root.path
        let item = MovedItem(
            original: URL(filePath: "\(root)/\(original)"), trashed: URL(filePath: "\(root)/\(trashed)"))

        return scene.restoreGuard.allows(item, of: app ?? scene.zed)
    }

    @Test(arguments: [
        "Applications/Zed.app",
        "home/Applications/Chrome Apps.localized/Docs.app",
        "home/Library/Caches/dev.zed.Zed",
        "home/Library/Containers/dev.zed.Zed/Data/Library/Caches/images",
        "home/Library/Application Support/Google/Chrome",
        "home/.zed",
        "home/.config/zed",
        "Library/LaunchDaemons/dev.zed.Zed.plist",
    ])
    func allowsPlacesFilesAreTakenFrom(path: String) {
        #expect(allows(path))
    }

    @Test(arguments: [
        "home/Documents/x",
        "home/.ssh",
        "home/.config",
        "home/Library/Mail/x",
        "home/Library/Caches",
        "home/Library/Application Support/CrashReporter",
        "home/Library/Application Support/AddressBook/x",
        "home/Library/Preferences/com.apple.finder.plist",
        "home/Library/Caches/../Mail/x",
        "Applications/tool",
        "Applications/A/B/C.app",
        "Applications/Zed.app/Contents/x.app",
        "Library/Frameworks/x",
    ])
    func refusesOtherPlaces(path: String) {
        #expect(!allows(path))
    }

    @Test func appleAppMayReturnItsOwnFiles() {
        #expect(allows("home/Library/Caches/com.apple.dt.Xcode", app: KnownApps.xcode))
        #expect(!allows("home/Library/Caches/com.apple.finder", app: KnownApps.xcode))
    }

    @Test func takesFilesOnlyFromTheTrashAndTheHoldingFolder() throws {
        try scene.mac.addFolder("Removed/1")
        try scene.mac.addFolder("Trash/folder")

        #expect(allows("home/.zed", from: "Removed/1/x"))
        #expect(!allows("home/.zed", from: "Removed/x"))
        #expect(!allows("home/.zed", from: "Trash/folder/x"))
        #expect(!allows("home/.zed", from: "home/Documents/x"))
        #expect(!allows("home/.zed", from: "Trash/../home/x"))
    }

    @Test func refusesALinkOnTheWayBack() throws {
        let documents = try scene.mac.addFolder("home/Documents")
        let link = scene.mac.homeLibrary.appending(path: "Caches/Google")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: documents)

        #expect(!allows("home/Library/Caches/Google/Chrome"))
    }
}
