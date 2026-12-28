import SwiftUI
import iCleanerCore

struct iCleanerApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var themeStore = ThemeStore()
    @State private var appList: AppListModel
    @State private var leftovers = LeftoversModel()
    @State private var diskAccess = DiskAccessModel()
    @State private var history = HistoryModel()
    @State private var orphans = OrphansModel()
    @State private var removal: RemovalModel
    @State private var updates: UpdateModel

    init() {
        let appList = AppListModel()

        _appList = State(initialValue: appList)
        let removal = RemovalModel.system(appList: appList)

        _removal = State(initialValue: removal)
        _updates = State(initialValue: .system(removal: removal))
    }

    private func open(_ page: OpenPage) {
        removal.dismiss()
        appList.page = page
    }

    var body: some Scene {
        Window("iCleaner", id: "main") {
            MainWindow(
                appList: appList, leftovers: leftovers, diskAccess: diskAccess, history: history, orphans: orphans,
                removal: removal, updates: updates
            )
            .environment(themeStore)
            .preferredColorScheme(.dark)
            .onAppear {
                appDelegate.removal = removal
                appList.load()
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 700)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("О программе iCleaner") { appList.page = .settings }
                    .disabled(removal.isWorking)
            }
            CommandGroup(after: .appInfo) {
                Button("Проверить обновления…", action: updates.check)
                    .disabled(removal.isWorking)
            }
            CommandGroup(replacing: .appSettings) {
                Button("Настройки…") { appList.page = .settings }
                    .keyboardShortcut(",")
                    .disabled(removal.isWorking)
            }
            CommandGroup(after: .toolbar) {
                Button("Остатки") { open(.orphans) }
                    .disabled(removal.isWorking)

                Button("История") { open(.history) }
                    .keyboardShortcut("y")
                    .disabled(removal.isWorking)

                Button("Обновить список") { appList.load() }
                    .keyboardShortcut("r")
                    .disabled(removal.isWorking)
            }
        }
    }
}
