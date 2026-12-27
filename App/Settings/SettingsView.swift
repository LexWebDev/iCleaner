import SwiftUI

struct SettingsView: View {
    @Bindable var themeStore: ThemeStore
    let diskAccess: DiskAccessModel
    let updates: UpdateModel
    let languageStore: LanguageStore
    let restart: (() -> Void)?
    let close: () -> Void

    private var theme: Theme { themeStore.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 28)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section("Тема") { themes }
                    section("Язык") {
                        LanguageCard(store: languageStore, theme: theme, restart: restart)
                    }
                    section("Доступ к диску") { access }
                    section("Обновления") { UpdateCard(model: updates, theme: theme) }
                    section("О программе") { AboutCard() }
                }
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 36)
        .padding(.top, 48)
        .onAppear(perform: diskAccess.refresh)
    }

    private var header: some View {
        HStack {
            Text("Настройки")
                .font(.system(size: 30, weight: .semibold))
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Button("Готово", action: close)
                .buttonStyle(ActionButtonStyle(theme: theme))
                .keyboardShortcut(.cancelAction)
        }
    }

    private var themes: some View {
        HStack(spacing: 16) {
            ForEach(ThemeID.allCases, id: \.self) { themeID in
                ThemeCard(theme: .theme(for: themeID), isSelected: themeStore.selected == themeID) {
                    withAnimation(.easeOut(duration: 0.3)) { themeStore.selected = themeID }
                }
            }
        }
    }

    private var access: some View {
        HStack(spacing: 14) {
            Image(systemName: diskAccess.hasAccess ? "checkmark.circle.fill" : "lock.fill")
                .font(.title2)
                .foregroundStyle(theme.highlight)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(diskAccess.hasAccess ? "Есть" : "Нет").fontWeight(.medium)

                Text(diskAccess.hasAccess ? "iCleaner видит все папки приложений" : "Список хвостов будет неполным")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 16)

            if !diskAccess.hasAccess {
                Button("Открыть настройки macOS", action: SystemSettings.openDiskAccess).buttonStyle(.plain)
            }
        }
        .settingsCard()
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)

            content()
        }
    }
}

extension View {
    func settingsCard() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.06), in: .rect(cornerRadius: 14))
    }
}
