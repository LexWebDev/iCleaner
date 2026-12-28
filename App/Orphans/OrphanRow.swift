import AppKit
import SwiftUI
import iCleanerCore

struct OrphanRow: View {
    let group: OrphanGroup
    let model: OrphansModel
    let theme: Theme

    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                tickButton
                openButton
            }
            .padding(.vertical, 10)

            if isOpen {
                files
            }

            Divider()
        }
    }

    private var tickButton: some View {
        Button {
            model.toggle(group)
        } label: {
            TickBox(state: model.isSelected(group) ? .on : .off, theme: theme)
                .padding(6)
                .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .accessibilityLabel(group.name)
        .accessibilityAddTraits(model.isSelected(group) ? .isSelected : [])
    }

    private var openButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) { isOpen.toggle() }
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name)
                        .font(.title3)
                        .fontWeight(.medium)
                        .lineLimit(1)

                    Text(OrphanText.summary(of: group, modified: model.modified(of: group)))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                SizeLabel(size: model.size(of: group)).foregroundStyle(.secondary)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .accessibilityHint("Показать файлы")
    }

    private var files: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(group.files) { file in
                VStack(alignment: .leading, spacing: 1) {
                    Text(LeftoverText.path(of: file.url))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(OrphanText.reason(file))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .help(file.url.path(percentEncoded: false))
                .accessibilityElement(children: .combine)
                .contextMenu {
                    Button("Показать в Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([file.url])
                    }
                }
            }
        }
        .padding(.leading, 44)
        .padding(.bottom, 14)
    }
}
