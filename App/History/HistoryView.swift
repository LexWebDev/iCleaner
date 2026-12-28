import SwiftUI
import iCleanerCore

struct HistoryView: View {
    let model: HistoryModel
    let removal: RemovalModel
    let theme: Theme
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 22)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.entries) { entry in
                        HistoryRow(entry: entry, size: model.size(of: entry), theme: theme) {
                            removal.restore(entry, sizes: model.originalSizes(of: entry))
                        }
                    }
                }
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .overlay { emptyState }
        }
        .padding(.horizontal, 36)
        .padding(.top, 48)
        .disabled(removal.isWorking)
        .opacity(removal.isWorking ? 0.5 : 1)
        .onAppear { model.load() }
    }

    private var header: some View {
        HStack {
            Text("История")
                .font(.system(size: 30, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Button("Готово", action: close)
                .buttonStyle(ActionButtonStyle(theme: theme))
                .keyboardShortcut(.cancelAction)
        }
    }

    @ViewBuilder private var emptyState: some View {
        if model.isLoading && model.entries.isEmpty {
            ProgressView().controlSize(.small)
        } else if model.entries.isEmpty {
            Text("Здесь появятся удалённые приложения")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }
}
