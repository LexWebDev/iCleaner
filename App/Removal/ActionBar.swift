import SwiftUI
import iCleanerCore

struct ActionBar: View {
    let removal: RemovalModel
    let leftovers: LeftoversModel
    let theme: Theme

    private var appName: String { leftovers.app?.displayName ?? "" }

    var body: some View {
        HStack(spacing: 14) {
            message.frame(maxWidth: .infinity, alignment: .leading)

            buttons
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 36)
        .padding(.vertical, 16)
        .background(.black.opacity(0.14))
        .animation(.easeOut(duration: 0.2), value: removal.state)
    }

    @ViewBuilder private var message: some View {
        switch removal.state {
        case .confirmShared(let apps) where apps.isEmpty:
            question("Отмеченные общие файлы нужны и другим приложениям. Удалить и их?")
        case .confirmShared(let apps):
            question("Отмеченные общие файлы использует также \(apps.formatted(.list(type: .and))). Удалить и их?")
        case .confirmQuit where leftovers.mode == .remove:
            question("\(appName): приложение запущено. Завершить и удалить?")
        case .confirmQuit:
            question("\(appName): приложение запущено. Завершить и очистить?")
        case .confirmForceQuit:
            question("\(appName) не закрывается. Завершить принудительно? Несохранённое пропадёт.")
        case .working(let work):
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(Self.title(of: work))
            }
        case .idle, .finished, .restored:
            Text("Файлы уйдут в корзину, их можно вернуть").foregroundStyle(.secondary)
        }
    }

    private func question(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .fontWeight(.medium)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var buttons: some View {
        switch removal.state {
        case .confirmShared, .confirmQuit, .confirmForceQuit:
            Button("Отмена", action: removal.cancel)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut(.cancelAction)

            Button(confirmTitle) { removal.confirm() }
                .buttonStyle(ActionButtonStyle(theme: theme))
        case .idle:
            Button(leftovers.mode == .remove ? "Удалить" : "Очистить", action: start)
                .buttonStyle(ActionButtonStyle(theme: theme))
                .disabled(!leftovers.canStart)
        case .working, .finished, .restored:
            EmptyView()
        }
    }

    private var confirmTitle: LocalizedStringKey {
        switch removal.state {
        case .confirmQuit where leftovers.mode == .remove: "Завершить и удалить"
        case .confirmQuit: "Завершить и очистить"
        case .confirmForceQuit: "Завершить принудительно"
        default: "Удалить всё отмеченное"
        }
    }

    private func start() {
        guard let request = leftovers.request() else { return }

        removal.start(request)
    }

    private static func title(of work: RemovalState.Work) -> LocalizedStringKey {
        switch work {
        case .quitting: "Жду, пока приложение закроется…"
        case .removing, .cleaning: "Переношу в корзину…"
        case .restoring: "Возвращаю на место…"
        }
    }
}
