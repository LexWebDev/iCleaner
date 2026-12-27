import SwiftUI

struct DiskAccessView: View {
    let model: DiskAccessModel
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Нужен доступ к диску")
                .font(.system(size: 30, weight: .semibold))

            Text(
                "Без него macOS не показывает часть папок с данными приложений, и список хвостов будет неполным."
            )

            Text("Открой настройки, включи iCleaner в списке и перезапусти его.")

            Text("Если его там нет, перетащи его в список из Finder.")

            HStack(spacing: 14) {
                Button("Открыть настройки", action: SystemSettings.openDiskAccess)
                    .buttonStyle(ActionButtonStyle(theme: theme))

                Button("Показать iCleaner в Finder", action: SystemSettings.revealApp)
                    .buttonStyle(.plain)

                Button("Продолжить без доступа", action: model.dismiss)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: 560, alignment: .leading)
    }
}

struct DiskAccessWarning: View {
    var body: some View {
        HStack {
            Label("Список неполный: нет доступа к диску", systemImage: "lock")

            Spacer()

            Button("Открыть настройки", action: SystemSettings.openDiskAccess)
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 12)
        .background(.white.opacity(0.06))
    }
}
