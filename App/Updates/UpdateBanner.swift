import SwiftUI

struct UpdateBanner: View {
    let model: UpdateModel
    let theme: Theme

    @State private var showsChanges = false

    var body: some View {
        if model.phase != .idle {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(.white.opacity(0.07), in: .rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(theme.action.opacity(0.35)) }
                .padding(.horizontal, 14)
                .padding(.top, 8)
        }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .idle: EmptyView()
        case .misplaced: message("Перетащи iCleaner в «Программы», чтобы он мог обновляться")
        case .checking: progress("Проверяем обновления…", value: nil)
        case .available(let version): available(version)
        case .downloading(let value): progress(downloadTitle(value), value: value)
        case .waiting: message("Обновление готово. Установим, когда закончишь с файлами")
        case .installing: progress("Устанавливаем…", value: nil)
        case .upToDate: closable("У тебя последняя версия")
        case .failed(let reason): failure(reason)
        }
    }

    private func available(_ version: NewVersion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Вышла версия \(version.number)").fontWeight(.semibold)

            if showsChanges {
                ScrollView {
                    Text(verbatim: version.changes)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 140)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if !version.changes.isEmpty {
                    Button(showsChanges ? "Свернуть" : "Что нового") { showsChanges.toggle() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Обновить", action: model.install)
                    .buttonStyle(ActionButtonStyle(theme: theme, isCompact: true))
            }
        }
    }

    private func failure(_ reason: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            closable("Не удалось обновить")

            Text(verbatim: reason)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button("Повторить", action: model.check)
                .buttonStyle(ActionButtonStyle(theme: theme, isCompact: true))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func progress(_ title: LocalizedStringKey, value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).monospacedDigit()

            ProgressView(value: value)
                .progressViewStyle(.linear)
                .tint(theme.action)
                .accessibilityHidden(true)
        }
    }

    private func closable(_ title: LocalizedStringKey) -> some View {
        HStack {
            Text(title).fontWeight(.medium)

            Spacer()

            Button("Закрыть", systemImage: "xmark", action: model.dismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
        }
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text).fixedSize(horizontal: false, vertical: true)
    }

    private func downloadTitle(_ value: Double?) -> LocalizedStringKey {
        guard let value else { return "Скачиваем…" }

        return "Скачиваем… \(Int(value * 100)) %"
    }
}
