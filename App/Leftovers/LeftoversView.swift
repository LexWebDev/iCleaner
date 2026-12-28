import SwiftUI
import iCleanerCore

struct LeftoversView: View {
    @Bindable var model: LeftoversModel
    let app: AppIdentity
    let theme: Theme
    var explainsUnreadable = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, 22)

            ModeSwitch(mode: $model.mode)
                .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.groups) { group in
                        FileGroupView(group: group, model: model, appName: app.displayName, theme: theme)
                    }

                    if model.mode == .clean && !model.isScanning && model.groups.isEmpty {
                        Text("Кэша у этого приложения не нашлось").foregroundStyle(.secondary)
                    }

                    if explainsUnreadable, let note = LeftoverText.unreadable(model.unreadable) {
                        Label(note, systemImage: "lock")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 14)
                    }
                }
                .padding(.bottom, 16)
            }
            .id(app.id)
        }
        .padding(.horizontal, 36)
        .padding(.top, 40)
    }

    private var header: some View {
        HStack(spacing: 18) {
            AppIcon(bundleURL: app.bundleURL, side: 76)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.displayName)
                    .font(.system(size: 30, weight: .semibold))
                    .lineLimit(1)

                if let version = app.version {
                    Text("Версия \(version)").foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 0) {
                Text(model.selectedSize, format: .byteCount(style: .file))
                    .font(.system(size: 38, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(theme.highlight)

                Text(model.isSelectedSizeReady ? "освободится" : "считаем…").foregroundStyle(.secondary)
            }
            .fixedSize()
            .accessibilityElement(children: .combine)
        }
    }
}
