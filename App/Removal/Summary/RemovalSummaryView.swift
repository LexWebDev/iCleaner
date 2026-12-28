import SwiftUI
import iCleanerCore

struct RemovalSummaryView: View {
    let removal: RemovalModel
    let theme: Theme

    private var appName: String { removal.request?.app.displayName ?? "" }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 26) {
                    content
                    buttons
                }
                .frame(maxWidth: 440)
                .padding(36)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @ViewBuilder private var content: some View {
        switch removal.state {
        case .finished(let report): finished(report)
        case .restored(let outcome): restored(outcome)
        default: EmptyView()
        }
    }

    private var buttons: some View {
        HStack(spacing: 18) {
            if removal.canRestore {
                Button("Вернуть") { removal.restore() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }

            Button("Готово", action: removal.dismiss)
                .buttonStyle(ActionButtonStyle(theme: theme))
                .keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder private func finished(_ report: RemovalReport) -> some View {
        if let error = report.applicationError {
            icon(.needsAttention)
            heading("\(appName) остаётся на месте", details: Text(RemovalText.reason(error)))
            Text("Его файлы не тронуты.").foregroundStyle(.secondary)
            automationHelp([error])
        } else {
            trashed(report)
            FileList(title: "Не дошло до корзины, лежит в папке iCleaner", urls: places(.holdingFolder, in: report))
            FileList(title: "Убрано, но macOS не сказала куда", urls: places(.unknown, in: report))
            FailureList(title: "Осталось на месте", failures: report.failed)
            automationHelp(Array(report.failed.values))
        }
    }

    @ViewBuilder private func trashed(_ report: RemovalReport) -> some View {
        let trashedURLs = places(.trash, in: report)
        let isCleaning = removal.request?.mode == .clean

        if trashedURLs.isEmpty {
            icon(.needsAttention)
            heading("В корзину ничего не попало")
        } else {
            icon(isCleaning ? .cleaned : .trashed)

            VStack(spacing: 4) {
                if removal.freedSize > 0 {
                    Text(removal.freedSize, format: .byteCount(style: .file))
                        .font(.system(size: 52, weight: .semibold))
                        .foregroundStyle(theme.highlight)
                }

                heading(
                    isCleaning ? "\(appName): очищено" : "\(appName) в корзине", details: trashDetails(report))
            }

            groups(of: trashedURLs)
        }
    }

    private func trashDetails(_ report: RemovalReport) -> Text {
        let size = Text(
            removal.isFreedSizeExact
                ? "Место освободится, когда очистишь корзину."
                : "Место освободится, когда очистишь корзину. Измерить удалось не всё, на деле файлы весят больше.")
        guard report.needsRestart else { return size }

        return Text("\(size) Системная служба остановится после перезагрузки.")
    }

    @ViewBuilder private func restored(_ outcome: RestoreOutcome) -> some View {
        let isComplete = outcome.isComplete
        icon(isComplete ? .returned : .needsAttention)

        if isComplete {
            heading(
                removal.request?.mode == .clean ? "\(appName): файлы вернулись" : "\(appName) снова на месте",
                details: Text("Всё лежит там же, где было до удаления."))
        } else {
            heading("Вернулось не всё")
        }

        groups(of: outcome.returned)
        FailureList(title: "Не удалось вернуть", failures: outcome.failures)
        FileList(title: "iCleaner не может вернуть", urls: Array(outcome.unavailable.keys)) { url in
            outcome.unavailable[url]?.text
        }
        automationHelp(Array(outcome.failures.values))
    }

    @ViewBuilder private func icon(_ outcome: SummaryIcon.Outcome) -> some View {
        if let app = removal.request?.app {
            SummaryIcon(bundleURL: app.bundleURL, outcome: outcome, theme: theme)
        }
    }

    private func heading(_ title: LocalizedStringKey, details: Text? = nil) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 28, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            details?.foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func groups(of urls: [URL]) -> some View {
        if let request = removal.request, !urls.isEmpty {
            MovedGroupList(groups: MovedGroup.groups(of: urls, in: request), theme: theme)
        }
    }

    private func places(_ whereabouts: MovedItem.Whereabouts, in report: RemovalReport) -> [URL] {
        report.moved.filter { $0.whereabouts == whereabouts }.map(\.original)
    }

    @ViewBuilder private func automationHelp(_ errors: [TrashError]) -> some View {
        if errors.contains(.automationDenied) {
            Text("Разреши iCleaner управлять Finder: Конфиденциальность и безопасность → Автоматизация.")

            Button("Открыть настройки", action: SystemSettings.openAutomation)
        }
    }
}
