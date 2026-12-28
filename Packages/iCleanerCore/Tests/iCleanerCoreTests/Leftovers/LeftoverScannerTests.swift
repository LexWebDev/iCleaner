import Foundation
import Testing

@testable import iCleanerCore

struct LeftoverScannerTests {
    private let mac: FakeMac

    init() throws {
        mac = try FakeMac()
    }

    private var scanner: LeftoverScanner {
        LeftoverScanner(locations: SearchLocations(home: mac.home, localLibrary: mac.localLibrary))
    }

    private func events(
        for target: AppIdentity,
        others: [AppIdentity] = [],
        webApps: [URL] = []
    ) async -> [ScanEvent] {
        let apps = [target] + others
        let installed = InstalledApps(listed: apps, all: apps, chromeWebApps: webApps)

        return await scanner.scan(target, installed: installed).reduce(into: []) { $0.append($1) }
    }

    private func found(_ events: [ScanEvent]) -> [String: Leftover] {
        var result: [String: Leftover] = [:]
        for case .found(let leftover) in events where leftover.reason != .application {
            result[mac.relativePath(of: leftover.url)] = leftover
        }

        return result
    }

    @Test func firstEventIsTheAppItself() async throws {
        try mac.addFolder("home/Library/Caches/com.figma.Desktop")

        let events = await events(for: KnownApps.figma)
        let application = Leftover(
            url: KnownApps.figma.bundleURL, certainty: .certain, reason: .application, category: .application)

        #expect(events.first == .found(application))
        #expect(events.count == 2)
    }

    @Test(arguments: ["Caches", "Application Support/Caches"])
    func findsTheUpdateFolderNamedByTheApp(place: String) async throws {
        try mac.addFolder("home/Library/\(place)/figma-app-updater")
        try mac.addFolder("home/Library/\(place)/other-updater")
        let figma = AppIdentity(
            bundleURL: KnownApps.figma.bundleURL, bundleIdentifier: "com.figma.Desktop", names: ["Figma"],
            updaterFolderName: "figma-app-updater")
        let copy = AppIdentity(
            bundleURL: URL(filePath: "/Applications/Figma Beta.app"), bundleIdentifier: "com.figma.Beta",
            names: ["Figma Beta"], updaterFolderName: "figma-app-updater")

        let alone = found(await events(for: figma))
        let shared = found(await events(for: figma, others: [copy]))

        let folder = "home/Library/\(place)/figma-app-updater"
        #expect(Set(alone.keys) == [folder])
        #expect(alone[folder]?.certainty == .certain)
        #expect(alone[folder]?.reason == .updaterFolder)
        #expect(alone[folder]?.category == .cache)
        #expect(shared[folder]?.sharedWith == ["Figma Beta"])
    }

    @Test func findsTheMozillaUpdatesOfThisAppOnly() async throws {
        let updates = "home/Library/Caches/Mozilla/updates"
        let own = try mac.addFolder("\(updates)/Applications/Firefox")
        let foreign = try mac.addFolder("\(updates)/Applications/Zen")
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let removalGuard = RemovalGuard(locations: locations, target: KnownApps.firefox, webApps: [])

        let found = found(await events(for: KnownApps.firefox))

        #expect(Array(found.keys) == ["\(updates)/Applications/Firefox"])
        #expect(found.values.first?.certainty == .certain)
        #expect(found.values.first?.reason == .updaterFolder)
        #expect(found.values.first?.category == .cache)
        #expect(throws: Never.self) { try removalGuard.check(own) }
        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(foreign) }
        #expect(throws: TrashError.outsideAllowedFolders) { try removalGuard.check(own.deletingLastPathComponent()) }
    }

    @Test func mozillaUpdatesBehindALinkAreIgnored() async throws {
        let documents = try mac.addFolder("home/Documents/updates")
        try mac.addFolder("home/Documents/updates/Applications/Firefox")
        let mozilla = try mac.addFolder("home/Library/Caches/Mozilla")
        try FileManager.default.createSymbolicLink(
            at: mozilla.appending(path: "updates"), withDestinationURL: documents)

        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let removalGuard = RemovalGuard(locations: locations, target: KnownApps.firefox, webApps: [])

        #expect(found(await events(for: KnownApps.firefox)).isEmpty)
        #expect(throws: TrashError.outsideAllowedFolders) {
            try removalGuard.check(mozilla.appending(path: "updates/Applications/Firefox"))
        }
    }

    @Test func looksIntoUserAndLocalLibrary() async throws {
        try mac.addFile("home/Library/Preferences/com.figma.Desktop.plist")
        try mac.addFile("home/Library/Preferences/ByHost/com.figma.Desktop.ABC.plist")
        try mac.addFolder("Library/Application Support/Figma")
        try mac.addFile("Library/LaunchDaemons/com.figma.agent.plist")

        let found = found(await events(for: KnownApps.figma))

        #expect(
            Set(found.keys) == [
                "home/Library/Preferences/com.figma.Desktop.plist",
                "home/Library/Preferences/ByHost/com.figma.Desktop.ABC.plist",
                "Library/Application Support/Figma",
                "Library/LaunchDaemons/com.figma.agent.plist",
            ])
    }

    @Test(arguments: ["Documents", "Downloads", "Desktop", "Pictures", "Public"])
    func neverLooksIntoPersonalFolders(folder: String) async throws {
        try mac.addFolder("home/\(folder)/Figma")

        #expect(found(await events(for: KnownApps.figma)).isEmpty)
    }

    @Test func offersOnlyTheVendorChild() async throws {
        try mac.addFolder("home/Library/Application Support/Google/Chrome")
        try mac.addFolder("home/Library/Application Support/Google/DriveFS")

        let found = found(await events(for: KnownApps.chrome, others: [KnownApps.googleDrive]))

        #expect(Array(found.keys) == ["home/Library/Application Support/Google/Chrome"])
        #expect(found.values.first?.certainty == .certain)
    }

    @Test func sameNameInsideForeignFolderIsIgnored() async throws {
        try mac.addFolder("home/Library/Application Support/Notebook/Figma")

        #expect(found(await events(for: KnownApps.figma)).isEmpty)
    }

    @Test func containerWithDocumentsIsNotPreselected() async throws {
        try mac.addFile("home/Library/Containers/com.figma.Desktop/Data/Documents/draft.fig")
        try mac.addFolder("home/Library/Containers/com.figma.agent/Data/Documents")

        let found = found(await events(for: KnownApps.figma))
        let withDocuments = try #require(found["home/Library/Containers/com.figma.Desktop"])
        let withoutDocuments = try #require(found["home/Library/Containers/com.figma.agent"])

        #expect(withDocuments.mayContainDocuments && !withDocuments.isPreselected)
        #expect(!withoutDocuments.mayContainDocuments && withoutDocuments.isPreselected)
    }

    @Test func groupContainerWithDocumentsIsNotPreselected() async throws {
        try mac.addFile("home/Library/Group Containers/T8RA8NE3B7.com.figma.Desktop/Documents/draft.fig")

        let found = found(await events(for: KnownApps.figma))

        #expect(found.values.map(\.mayContainDocuments) == [true])
    }

    @Test func containerThatCannotBeCheckedIsNotPreselected() async throws {
        let data = try mac.addFolder("home/Library/Containers/com.figma.Desktop/Data")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: data.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: data.path) }

        let found = found(await events(for: KnownApps.figma))

        #expect(found.values.map(\.isPreselected) == [false])
    }

    @Test func uuidContainerIsMatchedByMetadata() async throws {
        let container = "home/Library/Containers/2FD6ACC5-1DB7-57F3-BC27-79AED949D5EC"
        let metadata = try PropertyListSerialization.data(
            fromPropertyList: ["MCMMetadataIdentifier": "com.figma.Desktop"], format: .binary, options: 0)
        try mac.addFile("\(container)/.com.apple.containermanagerd.metadata.plist", contents: metadata)

        #expect(found(await events(for: KnownApps.figma))[container]?.reason == .bundleIdentifier)
    }

    @Test func symlinkIsReportedButNotFollowed() async throws {
        let target = try mac.addFolder("home/Documents/Google")
        try mac.addFolder("home/Documents/Google/Chrome")
        let caches = try mac.addFolder("home/Library/Caches")
        try FileManager.default.createSymbolicLink(at: caches.appending(path: "Google"), withDestinationURL: target)
        try FileManager.default.createSymbolicLink(
            at: caches.appending(path: "com.google.Chrome"), withDestinationURL: target)

        let found = found(await events(for: KnownApps.chrome))

        #expect(Array(found.keys) == ["home/Library/Caches/com.google.Chrome"])
    }

    @Test func lockedFolderIsReported() async throws {
        let locked = try mac.addFolder("home/Library/Containers")
        try mac.addFolder("home/Library/Caches/com.figma.Desktop")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: locked.path) }

        let events = await events(for: KnownApps.figma)
        let unreadable = events.compactMap { event in
            if case .unreadable(let url) = event { mac.relativePath(of: url) } else { nil }
        }

        #expect(unreadable == ["home/Library/Containers"])
        #expect(found(events)["home/Library/Caches/com.figma.Desktop"] != nil)
    }

    @Test func dotFoldersAreOfferedOnceAndUnticked() async throws {
        try mac.addFolder("home/.figma")
        try mac.addFolder("home/.config/figma")

        let found = found(await events(for: KnownApps.figma))

        #expect(found.count == 2)
        #expect(found.values.allSatisfy { $0.certainty == .possible && $0.reason == .nameOnly })
    }

    @Test func dotFolderNamedByTheIdentifierIsOffered() async throws {
        let folder = try mac.addFolder("home/.vscode")
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let removalGuard = RemovalGuard(locations: locations, target: KnownApps.vsCode, webApps: [])

        let found = found(await events(for: KnownApps.vsCode))

        #expect(found["home/.vscode"]?.certainty == .possible)
        #expect(throws: Never.self) { try removalGuard.check(folder) }
    }

    @Test func filesAreSortedByMeaning() async throws {
        let paths: [String: FileCategory] = [
            "home/Library/Caches/com.figma.Desktop": .cache,
            "home/Library/Logs/Figma": .logs,
            "home/Library/Application Support/CrashReporter/Figma_1.plist": .logs,
            "home/Library/HTTPStorages/com.figma.Desktop": .data,
            "home/Library/Preferences/com.figma.Desktop.plist": .data,
        ]
        for path in paths.keys {
            try mac.addFile(path)
        }

        let finds = found(await events(for: KnownApps.figma))

        for (path, category) in paths where finds[path] != nil || !path.contains("CrashReporter") {
            #expect(finds[path]?.category == category, "\(path)")
        }
    }

    @Test func chromeOffersItsWebApps() async throws {
        let webApp = try mac.addApp("Gmail", id: "com.google.Chrome.app.fmgj", at: "home/Applications/Chrome Apps")

        let chromeFinds = found(await events(for: KnownApps.chrome, webApps: [webApp]))
        let figmaFinds = found(await events(for: KnownApps.figma, webApps: [webApp]))

        #expect(chromeFinds.values.map(\.reason) == [.chromeWebApp])
        #expect(chromeFinds.values.map(\.certainty) == [.possible])
        #expect(figmaFinds.isEmpty)
    }

    @Test func cancellationStopsTheStream() async throws {
        let fileCount = 5_000
        for number in 1...fileCount {
            try mac.addFolder("home/Library/Caches/com.figma.Desktop.\(number)")
        }

        let stream = scanner.scan(KnownApps.figma, installed: InstalledApps(listed: [], all: [KnownApps.figma]))
        let reader = Task(priority: .high) {
            var count = 0
            for await _ in stream {
                count += 1
                withUnsafeCurrentTask { $0?.cancel() }
            }

            return count
        }

        #expect(await reader.value < fileCount)
    }
}
