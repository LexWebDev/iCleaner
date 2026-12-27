import SwiftUI
import iCleanerCore

struct FileGroupView: View {
    let group: FileGroup
    let model: LeftoversModel
    let appName: String
    let theme: Theme

    @State private var isOpen = false

    private var isExpandable: Bool { group.kind != .category(.application) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                tickButton
                openButton
            }
            .padding(.vertical, 13)

            if isOpen {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(group.parts) { part in
                        LeftoverRow(part: part, model: model, theme: theme)
                    }
                }
                .padding(.leading, 32)
                .padding(.bottom, 12)
            }

            Divider()
        }
    }

    private var tickButton: some View {
        Button {
            model.toggle(group)
        } label: {
            TickBox(state: model.tick(of: group), theme: theme)
                .opacity(model.canToggle(group) ? 1 : 0.5)
                .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .disabled(!model.canToggle(group))
        .accessibilityLabel(LeftoverText.title(of: group.kind, appName: appName))
        .accessibilityValue(model.tick(of: group) == .off ? "Не отмечено" : "Отмечено")
    }

    private var openButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) { isOpen.toggle() }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    LeftoverText.title(of: group.kind, appName: appName)
                        .font(.title3)
                        .fontWeight(.medium)

                    LeftoverText.explanation(of: group)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                SizeLabel(size: model.size(of: group)).font(.title3)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .opacity(isExpandable ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .disabled(!isExpandable)
        .accessibilityHint(isExpandable ? "Показать файлы" : "")
    }
}
