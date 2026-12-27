import AppKit
import SwiftUI
import iCleanerCore

struct LeftoverRow: View {
    let part: AppPart
    let model: LeftoversModel
    let theme: Theme

    var body: some View {
        Button {
            model.toggle(part)
        } label: {
            HStack(spacing: 12) {
                TickBox(state: model.isSelected(part) ? .on : .off, theme: theme)
                    .opacity(model.canToggle(part) ? 1 : 0.5)

                VStack(alignment: .leading, spacing: 1) {
                    Text(LeftoverText.path(of: part))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(LeftoverText.details(of: part, mode: model.mode))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                SizeLabel(size: model.size(of: part)).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .disabled(!model.canToggle(part))
        .padding(.vertical, 6)
        .help(part.url.path(percentEncoded: false))
        .accessibilityAddTraits(model.isSelected(part) ? .isSelected : [])
        .contextMenu {
            Button("Показать в Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([part.url])
            }
        }
    }
}
