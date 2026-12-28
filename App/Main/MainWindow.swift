import SwiftUI
import iCleanerCore

struct MainWindow: View {
    let appList: AppListModel
    let leftovers: LeftoversModel
    let diskAccess: DiskAccessModel
    let history: HistoryModel
    let orphans: OrphansModel
    let removal: RemovalModel
    let updates: UpdateModel

    @Environment(ThemeStore.self) private var themeStore
    @State private var languageStore = LanguageStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HStack(spacing: 0) {
            AppListView(model: appList, updates: updates, theme: themeStore.current)
                .frame(width: 292)
                .disabled(removal.isWorking)

            VStack(spacing: 0) {
                detail.frame(maxWidth: .infinity, maxHeight: .infinity)

                if diskAccess.needsWarning {
                    DiskAccessWarning()
                }
            }
            .background { LivingBackground(theme: themeStore.current, isMoving: removal.isWorking) }
        }
        .frame(minWidth: 900, minHeight: 600)
        .ignoresSafeArea()
        .onChange(of: appList.selection?.bundleURL) { showSelection() }
        .onChange(of: appList.page) { oldPage, newPage in closeResult(leaving: oldPage, for: newPage) }
        .onChange(of: showsSummary) { refreshAfterSummary() }
        .onChange(of: scenePhase) { refreshAfterReturn() }
    }

    @ViewBuilder private var detail: some View {
        if appList.page == .settings {
            SettingsView(
                themeStore: themeStore, diskAccess: diskAccess, updates: updates, languageStore: languageStore,
                restart: canRestart ? { removal.whenSettled(Relaunch.now) } : nil
            ) { appList.page = .apps }
        } else if diskAccess.needsIntroduction {
            DiskAccessView(model: diskAccess, theme: themeStore.current)
        } else if showsSummary {
            RemovalSummaryView(removal: removal, theme: themeStore.current)
        } else if appList.page == .history {
            HistoryView(model: history, removal: removal, theme: themeStore.current) { appList.page = .apps }
        } else if appList.page == .orphans {
            OrphansView(
                model: orphans, removal: removal, theme: themeStore.current,
                explainsUnreadable: !diskAccess.needsWarning
            ) { appList.page = .apps }
        } else if let app = leftovers.app {
            VStack(spacing: 0) {
                LeftoversView(
                    model: leftovers, app: app, theme: themeStore.current,
                    explainsUnreadable: !diskAccess.needsWarning
                )
                .disabled(removal.state != .idle)
                .opacity(removal.isWorking ? 0.5 : 1)

                ActionBar(removal: removal, leftovers: leftovers, theme: themeStore.current)
            }
        } else {
            Text("Выбери приложение слева, и здесь появятся его файлы")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }

    private var canRestart: Bool {
        removal.state == .idle && !updates.isInstallingUpdate
    }

    private var showsSummary: Bool {
        switch removal.state {
        case .finished, .restored: true
        default: false
        }
    }

    private func showSelection() {
        guard let app = appList.selection else {
            leftovers.clear()
            return
        }
        removal.dismiss()

        leftovers.show(app, installed: appList.installed)
    }

    /// Settings must not take away «Вернуть».
    private func closeResult(leaving oldPage: OpenPage, for newPage: OpenPage) {
        guard oldPage.closesResult || newPage.closesResult else { return }

        removal.dismiss()
    }

    private func refreshAfterSummary() {
        guard removal.state == .idle else { return }

        showSelection()
    }

    private func refreshAfterReturn() {
        guard scenePhase == .active else { return }

        if !diskAccess.hasAccess {
            diskAccess.refresh()
        }
        if appList.page == .history, !removal.isWorking {
            history.load()
        }
        if appList.page == .orphans, !removal.isWorking {
            orphans.load()
        }
    }
}
