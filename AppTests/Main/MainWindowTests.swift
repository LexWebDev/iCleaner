import AppKit
import SwiftUI
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
@Suite(.serialized)
struct MainWindowTests {
    nonisolated private static let apps = (1...12).map { "App \($0)" }.map { name in
        AppIdentity(
            bundleURL: URL(filePath: "/nowhere/\(name).app"), bundleIdentifier: "com.example.\(name)", names: [name])
    }

    private let appList = AppListModel(
        loadApps: { InstalledApps(listed: apps, all: apps) },
        measure: { _ in AsyncStream { $0.finish() } }
    )
    private let leftovers = LeftoversModel(
        scan: { _, _ in AsyncStream { $0.finish() } },
        findParts: { _ in [] },
        measure: fixedSizes([:])
    )

    @Test func selectionOpensThePage() async throws {
        let window = try await openWindow()
        defer { window.close() }

        appList.selection = Self.apps[1]
        try await waitUntil { leftovers.app == Self.apps[1] }

        #expect(leftovers.app == Self.apps[1])
    }

    @Test(arguments: [OpenPage.history, .orphans])
    func resultClosesWithItsPage(page: OpenPage) async throws {
        let removal = Self.harmlessRemoval()
        let window = try await openWindow(removal: removal)
        defer { window.close() }
        appList.page = page
        try await Task.sleep(for: .milliseconds(100))
        await removal.restore(TestHistory.entry([TestHistory.cache]), sizes: [:])?.value
        #expect(removal.state != .idle)

        appList.page = .apps
        try await waitUntil { removal.state == .idle }

        #expect(removal.state == .idle)
    }

    @Test func resultOfARemovalStaysWhileSettingsAreOpen() async throws {
        let removal = Self.harmlessRemoval()
        let window = try await openWindow(removal: removal)
        defer { window.close() }
        let request = RemovalRequest(app: Self.apps[0], mode: .remove, leftovers: [], parts: [], sizes: [:])
        await removal.start(request)?.value

        for page in [OpenPage.settings, .apps] {
            appList.page = page
            try await Task.sleep(for: .milliseconds(100))
            #expect(removal.state == .finished(RemovalReport()))
        }

        appList.page = .history
        try await waitUntil { removal.state == .idle }
        #expect(removal.state == .idle)
    }

    @Test(arguments: [0.05, 0.5, 0.95])
    func nothingCoversTheList(horizontalPosition: Double) async throws {
        let window = try await openWindow()
        defer { window.close() }
        let table = try #require(table(in: window))

        let points = (0..<table.numberOfRows).map { row in
            let frame = table.rect(ofRow: row)
            return NSPoint(x: frame.minX + frame.width * horizontalPosition, y: frame.midY)
        }
        let visiblePoints = points.filter(table.visibleRect.contains)
        #expect(visiblePoints.count >= points.count - 1)

        for point in visiblePoints {
            #expect(try isTable(table, under: point, in: window), "at \(point)")
        }
    }

    private static func harmlessRemoval() -> RemovalModel {
        RemovalModel(runningApps: ClosedApps(), perform: { _ in RemovalReport() }, restore: { _ in [:] }, reload: {})
    }

    private func openWindow(
        removal: RemovalModel = harmlessRemoval(), history: HistoryModel = HistoryModel(readEntries: { [] })
    ) async throws -> NSWindow {
        let view = MainWindow(
            appList: appList, leftovers: leftovers, diskAccess: DiskAccessModel(probe: { true }),
            history: history, orphans: OrphansModel(search: { OrphanSearch(groups: []) }), removal: removal,
            updates: TestUpdates.available)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 700),
            styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.environment(ThemeStore()).preferredColorScheme(.dark))

        await appList.load().value
        try await waitUntil { table(in: window)?.numberOfRows == Self.apps.count }

        return window
    }

    private func isTable(_ table: NSTableView, under point: NSPoint, in window: NSWindow) throws -> Bool {
        let frameView = try #require(window.contentView?.superview)
        let hit = frameView.hitTest(frameView.convert(point, from: table))

        return hit?.isDescendant(of: table) ?? false
    }

    private func table(in window: NSWindow) -> NSTableView? {
        window.contentView.flatMap(firstTable)
    }

    private func firstTable(in view: NSView) -> NSTableView? {
        if let table = view as? NSTableView { return table }

        return view.subviews.lazy.compactMap(firstTable).first
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<50 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}

private struct ClosedApps: RunningApps {
    func isRunning(_ app: AppIdentity) async -> Bool { false }
    func quit(_ app: AppIdentity, timeout: Duration) async -> Bool { true }
    func forceQuit(_ app: AppIdentity) async {}
}
