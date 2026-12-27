import SwiftUI

struct LanguageCard: View {
    @Bindable var store: LanguageStore
    let theme: Theme
    let restart: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                ForEach(AppLanguage.allCases, id: \.self, content: option)
            }

            if store.needsRestart {
                HStack {
                    Text("Язык сменится после перезапуска iCleaner")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 16)

                    Button("Перезапустить") { restart?() }
                        .buttonStyle(ActionButtonStyle(theme: theme, isCompact: true))
                        .disabled(restart == nil)
                }
            }
        }
        .settingsCard()
    }

    private func option(_ language: AppLanguage) -> some View {
        let isSelected = store.selected == language

        return Button {
            store.selected = language
        } label: {
            name(of: language)
                .fontWeight(isSelected ? .medium : .regular)
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.white.opacity(isSelected ? 0.2 : 0), in: .rect(cornerRadius: 8))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func name(of language: AppLanguage) -> Text {
        switch language {
        case .system: Text("Как в macOS")
        case .ukrainian: Text(verbatim: "Українська")
        case .russian: Text(verbatim: "Русский")
        case .english: Text(verbatim: "English")
        }
    }
}
