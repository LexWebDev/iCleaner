import AppKit
import SwiftUI
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] != nil))
struct WindowSnapshots {
    @Test(arguments: ThemeID.allCases)
    func mainWindow(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        let removal = Self.harmlessRemoval()

        try await render(window(appList, leftovers, removal), named: "main-\(themeID.rawValue)", theme: themeID)
    }

    @Test func cleaningAndItsQuestion() async throws {
        let (appList, leftovers) = try await figmaPage()
        leftovers.mode = .clean
        let removal = Self.harmlessRemoval(isAppOpen: true)
        try await render(window(appList, leftovers, removal), named: "clean")

        await removal.start(try #require(leftovers.request()))?.value
        try await render(window(appList, leftovers, removal), named: "clean-question")
    }

    @Test(arguments: ThemeID.allCases)
    func summary(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        let removal = Self.harmlessRemoval()
        await removal.start(try #require(leftovers.request()))?.value

        try await render(window(appList, leftovers, removal), named: "summary-\(themeID.rawValue)", theme: themeID)

        await removal.restore()?.value
        try await render(window(appList, leftovers, removal), named: "restored-\(themeID.rawValue)", theme: themeID)
    }

    @Test(arguments: ThemeID.allCases)
    func settings(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        appList.page = .settings

        try await render(
            window(appList, leftovers, Self.harmlessRemoval()), named: "settings-\(themeID.rawValue)", theme: themeID)
    }

    @Test(arguments: ThemeID.allCases)
    func updates(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        let window = window(appList, leftovers, Self.harmlessRemoval(), updates: TestUpdates.available)
        try await render(window, named: "update-\(themeID.rawValue)", theme: themeID)

        let theme = Theme.theme(for: themeID)
        let banners = VStack {
            ForEach(Array(TestUpdates.everyPhase.enumerated()), id: \.offset) { _, model in
                UpdateBanner(model: model, theme: theme).frame(width: 292)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.sidebar)
        try await render(banners, named: "banners-\(themeID.rawValue)", theme: themeID)
    }

    @Test(arguments: ThemeID.allCases)
    func history(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        appList.page = .history

        try await render(
            window(appList, leftovers, Self.harmlessRemoval(), history: TestHistory.everyKind),
            named: "history-\(themeID.rawValue)", theme: themeID)
    }

    @Test(arguments: ThemeID.allCases)
    func orphans(themeID: ThemeID) async throws {
        let (appList, leftovers) = try await figmaPage()
        let orphans = OrphansModel(
            search: { OrphanSearch(groups: [TestOrphans.trae, TestOrphans.atlas, TestOrphans.spotify]) },
            measure: fixedSizes(TestOrphans.sizes))
        await orphans.load().value
        orphans.toggle(TestOrphans.trae)
        appList.page = .orphans

        let removal = Self.harmlessRemoval()
        try await render(
            window(appList, leftovers, removal, orphans: orphans), named: "orphans-\(themeID.rawValue)",
            theme: themeID)
    }

    @Test func removedOrphans() async throws {
        let (appList, leftovers) = try await figmaPage()
        let orphans = OrphansModel(
            search: { OrphanSearch(groups: [TestOrphans.trae, TestOrphans.spotify]) },
            measure: fixedSizes(TestOrphans.sizes))
        await orphans.load().value
        orphans.toggle(TestOrphans.trae)
        orphans.toggle(TestOrphans.spotify)
        let removal = RemovalModel(
            runningApps: PretendedRunningApps(isOpen: false),
            perform: { request in
                RemovalReport(moved: request.parts.map { MovedItem(original: $0.url, trashed: $0.url) })
            }, restore: { _ in [:] }, reload: {})
        await removal.start(try #require(orphans.request()))?.value

        try await render(window(appList, leftovers, removal, orphans: orphans), named: "orphans-removed")
    }

    @Test func partlyReturned() async throws {
        let (appList, leftovers) = try await figmaPage()
        let removal = Self.harmlessRemoval()
        let entry = TestHistory.entry([
            TestHistory.item("/Applications/Figma.app", .application, .gone), TestHistory.cache,
            TestHistory.item("/Users/me/Library/Application Support/Figma", .data, .refused),
        ])
        await removal.restore(entry, sizes: [:])?.value

        try await render(window(appList, leftovers, removal), named: "partly-returned")
    }

    @Test func emptyHistory() async throws {
        let (appList, leftovers) = try await figmaPage()
        appList.page = .history

        try await render(window(appList, leftovers, Self.harmlessRemoval()), named: "history-empty")
    }

    @Test func diskAccess() async throws {
        let window = MainWindow(
            appList: AppListModel(), leftovers: LeftoversModel(), diskAccess: DiskAccessModel(probe: { false }),
            history: HistoryModel(readEntries: { [] }), orphans: OrphansModel(search: { OrphanSearch(groups: []) }),
            removal: Self.harmlessRemoval(), updates: TestUpdates.quiet)

        try await render(window, named: "disk-access")
    }

    @Test func unreadableFolders() async throws {
        let folders = ["Containers", "Cookies"].map { URL.homeDirectory.appending(path: "Library/\($0)") }
        let leftovers = LeftoversModel(scan: { _, _ in
            AsyncStream { continuation in
                folders.forEach { continuation.yield(.unreadable($0)) }
                continuation.finish()
            }
        })
        let (appList, _) = try await figmaPage()
        await leftovers.show(try #require(appList.selection), installed: appList.installed).value

        try await render(window(appList, leftovers, Self.harmlessRemoval()), named: "unreadable")
    }

    private func figmaPage() async throws -> (AppListModel, LeftoversModel) {
        let appList = AppListModel()
        let leftovers = LeftoversModel()
        appList.load()
        try await waitUntil { !appList.installed.listed.isEmpty }

        let figma = try #require(appList.installed.listed.first { $0.displayName == "Figma" })
        appList.selection = figma
        await leftovers.show(figma, installed: appList.installed).value

        return (appList, leftovers)
    }

    private func window(
        _ appList: AppListModel, _ leftovers: LeftoversModel, _ removal: RemovalModel,
        updates: UpdateModel = TestUpdates.quiet, history: [HistoryEntry] = [], orphans: OrphansModel? = nil
    ) -> MainWindow {
        MainWindow(
            appList: appList, leftovers: leftovers, diskAccess: DiskAccessModel(probe: { true }),
            history: HistoryModel(readEntries: { history }),
            orphans: orphans ?? OrphansModel(search: { OrphanSearch(groups: []) }), removal: removal, updates: updates)
    }

    private static func harmlessRemoval(isAppOpen: Bool = false) -> RemovalModel {
        RemovalModel(
            runningApps: PretendedRunningApps(isOpen: isAppOpen),
            perform: { request in
                let moved = [request.app.bundleURL] + request.leftovers.dropLast().map(\.url)
                var report = RemovalReport(moved: moved.map { MovedItem(original: $0, trashed: $0) })
                report.failed = request.leftovers.last.map { [$0.url: .cancelled] } ?? [:]
                report.needsRestart = true

                return report
            },
            restore: { _ in [:] },
            reload: {}
        )
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    private func render(_ view: some View, named name: String, theme: ThemeID = .deepWater) async throws {
        let suiteName = "WindowSnapshots-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let themeStore = ThemeStore(defaults: defaults)
        themeStore.selected = theme

        let folder = try #require(ProcessInfo.processInfo.environment["SNAPSHOT_DIR"])
        let hostingView = NSHostingView(rootView: view.environment(themeStore).preferredColorScheme(.dark))
        hostingView.frame = NSRect(x: 0, y: 0, width: 1080, height: 700)
        hostingView.appearance = NSAppearance(named: .darkAqua)
        let window = ActiveWindow(
            contentRect: hostingView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hostingView
        hostingView.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(1_200))
        hostingView.layoutSubtreeIfNeeded()

        let bitmap = try #require(hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds))
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        let png = try #require(bitmap.representation(using: .png, properties: [:]))

        try png.write(to: URL(filePath: folder).appending(path: "\(name).png"))
    }
}

private final class ActiveWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

private struct PretendedRunningApps: RunningApps {
    let isOpen: Bool

    func isRunning(_ app: AppIdentity) async -> Bool { isOpen }
    func quit(_ app: AppIdentity, timeout: Duration) async -> Bool { true }
    func forceQuit(_ app: AppIdentity) async {}
}
