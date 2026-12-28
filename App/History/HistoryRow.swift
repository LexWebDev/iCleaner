import SwiftUI
import iCleanerCore

struct HistoryRow: View {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true

        return formatter
    }()

    let entry: HistoryEntry
    let size: ItemSize
    let theme: Theme
    let restore: () -> Void

    @State private var isOpen = false

    private var status: HistoryStatus { HistoryStatus(of: entry) }
    private var canRestore: Bool { !entry.returnable.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                openButton

                if canRestore {
                    Button("Вернуть", action: restore)
                        .buttonStyle(.plain)
                        .foregroundStyle(theme.highlight)
                }
            }
            .padding(.vertical, 12)

            if isOpen {
                files
            }

            Divider()
        }
    }

    private var openButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) { isOpen.toggle() }
        } label: {
            HStack(spacing: 14) {
                AppIcon(bundleURL: iconURL, side: 36)
                    .opacity(canRestore ? 1 : 0.6)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.app.displayName)
                        .font(.title3)
                        .fontWeight(.medium)
                        .lineLimit(1)

                    details
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                if canRestore {
                    SizeLabel(size: size).foregroundStyle(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .opacity(entry.items.isEmpty ? 0 : 1)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PlainRowButtonStyle())
        .disabled(entry.items.isEmpty)
        .accessibilityHint(entry.items.isEmpty ? "" : "Показать файлы")
    }

    private var work: Text {
        if entry.isInterrupted { return Text("Прервано") }

        return Text(entry.isCleaning ? "Очищено" : "Удалено")
    }

    private var details: some View {
        let date = Text(verbatim: Self.dateFormatter.string(from: entry.date))

        return Text("\(work) · \(date) · \(Text(status.text))")
    }

    private var files: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(entry.items, id: \.original) { item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(LeftoverText.path(of: item.original))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(item.state.text)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .help(item.original.path(percentEncoded: false))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.leading, 50)
        .padding(.bottom, 14)
    }

    /// The app is not in its place any more, but its icon can be taken from the Trash.
    private var iconURL: URL {
        entry.returnable.first { $0.original.path == entry.app.bundleURL.path }?.trashed ?? entry.app.bundleURL
    }
}
