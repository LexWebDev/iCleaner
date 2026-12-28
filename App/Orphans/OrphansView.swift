import SwiftUI
import iCleanerCore

struct OrphansView: View {
    let model: OrphansModel
    let removal: RemovalModel
    let theme: Theme
    let explainsUnreadable: Bool
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, 18)

                list
            }
            .padding(.horizontal, 36)
            .padding(.top, 48)
            .disabled(removal.isWorking)
            .opacity(removal.isWorking ? 0.5 : 1)

            bottomBar
        }
        .onAppear { model.load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Остатки")
                    .font(.system(size: 30, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                Button("Готово", action: close)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .keyboardShortcut(.cancelAction)
            }

            Text("Этих приложений на маке не видно. Проверь и отметь лишнее.")
                .foregroundStyle(.secondary)

            if explainsUnreadable, let note = LeftoverText.unreadable(model.unreadable) {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(model.groups) { group in
                    OrphanRow(group: group, model: model, theme: theme)
                }
            }
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay { emptyState }
    }

    @ViewBuilder private var emptyState: some View {
        if model.isLoading && model.groups.isEmpty {
            ProgressView().controlSize(.small)
        } else if model.groups.isEmpty {
            Text("Остатков не нашлось")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 14) {
            message.frame(maxWidth: .infinity, alignment: .leading)

            if removal.state == .idle {
                Button("Убрать в корзину", action: start)
                    .buttonStyle(ActionButtonStyle(theme: theme))
                    .disabled(model.request() == nil)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 36)
        .padding(.vertical, 16)
        .background(.black.opacity(0.14))
    }

    @ViewBuilder private var message: some View {
        if removal.isWorking {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Переношу в корзину…")
            }
        } else if model.selectedSize > 0 {
            Text("Отмечено: \(model.selectedSize.formatted(.byteCount(style: .file)))")
                .foregroundStyle(.secondary)
        } else {
            Text("Файлы уйдут в корзину, их можно вернуть").foregroundStyle(.secondary)
        }
    }

    private func start() {
        guard let request = model.request() else { return }

        removal.start(request)
    }
}
