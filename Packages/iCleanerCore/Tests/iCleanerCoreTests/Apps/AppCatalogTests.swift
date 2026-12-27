import Foundation
import Testing

@testable import iCleanerCore

struct AppCatalogTests {
    private let mac: FakeMac

    init() throws {
        mac = try FakeMac()
    }

    private func load(foundBySpotlight urls: [URL] = []) async -> InstalledApps {
        let catalog = AppCatalog(
            roots: [mac.applications, mac.home.appending(path: "Applications")],
            systemRoots: [mac.root.appending(path: "System")],
            excludedRoots: [mac.homeLibrary, mac.localLibrary, mac.root.appending(path: "Volumes")],
            reader: AppIdentityReader(signatures: FakeSignatures()),
            finder: FakeAppFinder(urls: urls),
            ownIdentifier: "dev.alexmiller.iCleaner"
        )

        return await catalog.load()
    }

    @Test func listsAppsOneFolderDeep() async throws {
        try mac.addApp("Foo", id: "com.example.foo", at: "Applications/Tools")
        try mac.addApp("Bar", id: "com.example.bar", at: "Applications/One/Two")

        let installed = await load()

        #expect(installed.listed.map(\.displayName) == ["Foo"])
    }

    @Test func sortsLikeFinder() async throws {
        try mac.addApp("zoom", id: "com.example.zoom")
        try mac.addApp("App 10", id: "com.example.ten")
        try mac.addApp("App 2", id: "com.example.two")

        let installed = await load()

        #expect(installed.listed.map(\.displayName) == ["App 2", "App 10", "zoom"])
    }

    @Test func hidesSafariItselfAndChromeWebApps() async throws {
        try mac.addApp("Safari", id: "com.apple.Safari")
        try mac.addApp("iCleaner", id: "dev.alexmiller.iCleaner")
        try mac.addApp("Figma", id: "com.figma.Desktop")
        let webApp = try mac.addApp(
            "Gmail", id: "com.google.Chrome.app.fmgj", at: "home/Applications/Chrome Apps.localized")

        let installed = await load()

        #expect(installed.listed.map(\.displayName) == ["Figma"])
        #expect(installed.chromeWebApps.map { $0.resolvingSymlinksInPath() } == [webApp.resolvingSymlinksInPath()])
        #expect(!installed.all.contains { $0.bundleIdentifier.hasPrefix("com.google.Chrome.app.") })
    }

    @Test func systemAppsAreKnownButNotListed() async throws {
        try mac.addApp("Podcasts", id: "com.apple.podcasts", at: "System")

        let installed = await load()

        #expect(installed.listed.isEmpty)
        #expect(installed.all.map(\.displayName) == ["Podcasts"])
    }

    @Test func linkedAppIsKnownButNotListed() async throws {
        let realApp = try mac.addApp("Zed", id: "dev.zed.Zed", at: "elsewhere")
        try FileManager.default.createSymbolicLink(
            at: mac.applications.appending(path: "Zed.app"), withDestinationURL: realApp)

        let installed = await load(foundBySpotlight: [realApp])

        #expect(installed.listed.isEmpty)
        #expect(installed.all.map { mac.relativePath(of: $0.bundleURL) } == ["elsewhere/Zed.app"])
    }

    @Test func brokenAppDoesNotHideItsNeighbours() async throws {
        try mac.addFile("Applications/Broken.app/Contents/Info.plist", contents: Data("not a plist".utf8))
        try mac.addApp("Figma", id: "com.figma.Desktop")

        let installed = await load()

        #expect(installed.listed.map(\.displayName) == ["Figma"])
    }

    @Test(arguments: [
        "home/Library/Application Support/Figma",
        "Library/Backups",
        "Volumes/Figma",
        "home/.Trash",
        "home/Projects/DerivedData/Build",
        "home/Downloads/Bundle.app/Contents",
    ])
    func copyInsideLibraryOrVolumeIsNotAnInstall(folder: String) async throws {
        try mac.addApp("Figma", id: "com.figma.Desktop")
        let copy = try mac.addApp("Figma Desktop", id: "com.figma.Desktop", at: folder)

        let installed = await load(foundBySpotlight: [copy])

        #expect(installed.all.map(\.displayName) == ["Figma"])
    }

    @Test func copyInDownloadsCountsAsOwner() async throws {
        let app = try mac.addApp("FileZilla", id: "org.filezilla-project.filezilla", at: "home/Downloads")

        let installed = await load(foundBySpotlight: [app])

        #expect(installed.listed.isEmpty)
        #expect(installed.all.map(\.displayName) == ["FileZilla"])
    }

    @Test func appFoundTwiceIsCountedOnce() async throws {
        let app = try mac.addApp("Figma", id: "com.figma.Desktop")

        let installed = await load(foundBySpotlight: [app])

        #expect(installed.all.count == 1)
    }

    @Test func worksWithoutSpotlight() async throws {
        try mac.addApp("Figma", id: "com.figma.Desktop")

        let installed = await load(foundBySpotlight: [])

        #expect(installed.listed.map(\.displayName) == ["Figma"])
    }
}
