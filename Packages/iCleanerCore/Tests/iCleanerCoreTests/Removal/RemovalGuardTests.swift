import Foundation
import Testing

@testable import iCleanerCore

struct RemovalGuardTests {
    private let mac: FakeMac
    private let removalGuard: RemovalGuard

    init() throws {
        mac = try FakeMac()
        let chrome = AppIdentity(
            bundleURL: mac.applications.appending(path: "Google Chrome.app"),
            bundleIdentifier: "com.google.Chrome",
            names: ["Google Chrome"]
        )

        removalGuard = RemovalGuard(
            locations: SearchLocations(home: mac.home, localLibrary: mac.localLibrary),
            target: chrome,
            webApps: [mac.home.appending(path: "Applications/Chrome Apps.localized/Docs.app")]
        )
    }

    @Test(arguments: [
        "Applications/Google Chrome.app",
        "home/Applications/Chrome Apps.localized/Docs.app",
        "home/Library/Caches/com.google.Chrome",
        "home/Library/Application Support/Google/Chrome",
        "home/Library/Application Support/CrashReporter/Chrome.plist",
        "home/.config/google chrome",
        "Library/LaunchDaemons/com.google.keystone.plist",
    ])
    func guardAllowsWhatTheScannerOffers(path: String) throws {
        let item = try mac.addFile(path)

        #expect(throws: Never.self) { try removalGuard.check(item) }
    }

    @Test(arguments: [
        "home/Library/Application Support",
        "home/Library/Application Support/CrashReporter",
        "home/Library/Preferences/ByHost",
        "home/Library/Application Support/Google",
        "home/Library/Application Support/Zed/data",
        "home/Library/Caches/com.google.Chrome/Default/Cache",
        "home/Library",
        "home/Library/Mail",
        "home/Documents/x",
        "home/.ssh",
        "home/.zed",
        "Applications/Zed.app",
        "Applications",
        "Library/Frameworks/x",
    ])
    func guardRejectsRootsAndOutsiders(path: String) throws {
        let item = try mac.addFolder(path)

        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(item) }
    }

    @Test func guardAllowsAFolderNamedAfterTheAppItself() throws {
        let folder = try mac.addFolder("home/Library/Application Support/Figma")
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let figmaGuard = RemovalGuard(locations: locations, target: KnownApps.figma, webApps: [])

        #expect(throws: Never.self) { try figmaGuard.check(folder) }
    }

    @Test(arguments: [
        "home/Library/Caches/../../Documents",
        "home/Library/Caches/..",
        "home/Library/Caches/.",
        "home/Library/Caches/com.google.Chrome/../../Mail",
    ])
    func guardRejectsDotSegments(path: String) throws {
        try mac.addFolder("home/Library/Caches/com.google.Chrome")
        let item = try #require(URL(string: "file://\(mac.root.path)/\(path)"))

        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(item) }
    }

    @Test func guardRejectsFilesBehindALinkedFolder() throws {
        let documents = try mac.addFolder("home/Documents/Chrome").deletingLastPathComponent()
        try mac.addFolder("home/Library/Application Support")
        let link = mac.homeLibrary.appending(path: "Application Support/Google")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: documents)

        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(link.appending(path: "Chrome")) }
    }

    @Test func guardRejectsASearchFolderThatIsALink() throws {
        let documents = try mac.addFolder("home/Documents")
        let caches = mac.homeLibrary.appending(path: "Caches")
        try FileManager.default.createSymbolicLink(at: caches, withDestinationURL: documents)
        try mac.addFile("home/Documents/com.google.Chrome")

        #expect(throws: TrashError.outsideAllowedFolders) {
            try removalGuard.check(caches.appending(path: "com.google.Chrome"))
        }
    }

    @Test func guardAllowsALinkInsideASearchFolder() throws {
        let documents = try mac.addFolder("home/Documents")
        try mac.addFolder("home/Library/Caches")
        let link = mac.homeLibrary.appending(path: "Caches/com.google.Chrome")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: documents)

        #expect(throws: Never.self) { try removalGuard.check(link) }
    }

    @Test func onlyTheUpdateFolderOfTheAppMayGo() throws {
        let mac = try FakeMac()
        let own = try mac.addFolder("home/Library/Application Support/Caches/mjml-updater")
        let foreign = try mac.addFolder("home/Library/Application Support/Caches/cursor-updater")
        let app = AppIdentity(
            bundleURL: mac.applications.appending(path: "MJML.app"), bundleIdentifier: "com.mjmlio.mjmlapp",
            names: ["MJML"], updaterFolderName: "mjml-updater")
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let removalGuard = RemovalGuard(locations: locations, target: app, webApps: [])

        #expect(throws: Never.self) { try removalGuard.check(own) }
        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(foreign) }
        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(own.deletingLastPathComponent()) }
    }
}
