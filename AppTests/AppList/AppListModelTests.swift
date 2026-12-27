import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct AppListModelTests {
    private func loadedModel(_ apps: InstalledApps = TestApps.installed) async -> AppListModel {
        let model = AppListModel(loadApps: { apps }, measure: measure([TestApps.figma.bundleURL: 305]))
        await model.load().value

        return model
    }

    private func measure(_ sizes: [URL: Int64]) -> (InstalledApps) -> AsyncStream<MeasuredSize> {
        { installed in fixedSizes(sizes)(installed.listed.map(\.bundleURL)) }
    }

    @Test func showsAppsAndTheirSizes() async {
        let model = await loadedModel()

        #expect(model.visibleApps == [TestApps.docker, TestApps.figma, TestApps.zed])
        #expect(model.size(of: TestApps.figma) == .known(305))
        #expect(model.size(of: TestApps.zed) == .unknown)
    }

    @Test(arguments: ["fig", "FIG", " figma "])
    func searchIgnoresCaseAndSpaces(query: String) async {
        let model = await loadedModel()

        model.query = query

        #expect(model.visibleApps == [TestApps.figma])
    }

    @Test func settingsCloseWhenAnyRowIsClicked() async {
        let model = await loadedModel()
        model.selection = TestApps.figma

        for clicked in [TestApps.figma, TestApps.zed] {
            model.isSettingsOpen = true
            #expect(model.highlighted == nil)

            model.highlighted = clicked
            #expect(!model.isSettingsOpen)
            #expect(model.selection == clicked)
            #expect(model.highlighted == clicked)
        }
    }

    @Test func openSettingsDoNotForgetTheApp() async {
        let model = await loadedModel()
        model.selection = TestApps.figma
        model.isSettingsOpen = true

        model.highlighted = nil

        #expect(model.isSettingsOpen)
        #expect(model.selection == TestApps.figma)
    }

    @Test func reloadForgetsRemovedSelection() async {
        var apps = TestApps.installed
        let model = AppListModel(loadApps: { apps }, measure: measure([:]))
        await model.load().value
        model.selection = TestApps.figma

        apps = InstalledApps(listed: [TestApps.zed], all: [TestApps.zed])
        await model.load().value

        #expect(model.selection == nil)
        #expect(model.visibleApps == [TestApps.zed])
    }
}
