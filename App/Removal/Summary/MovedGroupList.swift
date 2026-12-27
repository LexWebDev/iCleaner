import SwiftUI
import iCleanerCore

struct MovedGroupList: View {
    let groups: [MovedGroup]
    let theme: Theme

    var body: some View {
        VStack(spacing: 0) {
            ForEach(groups) { group in
                row(group)

                if group.id != groups.last?.id {
                    Divider().opacity(0.5)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .background(.white.opacity(0.06), in: .rect(cornerRadius: 14))
    }

    private func row(_ group: MovedGroup) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol(of: group.category))
                .foregroundStyle(theme.highlight)
                .frame(width: 22)
                .accessibilityHidden(true)

            LeftoverText.title(of: .category(group.category), appName: "")

            Spacer(minLength: 16)

            if let bytes = group.bytes {
                Text(bytes, format: .byteCount(style: .file))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func symbol(of category: FileCategory) -> String {
        switch category {
        case .application: "macwindow"
        case .cache: "bolt.fill"
        case .media: "photo.fill"
        case .data: "slider.horizontal.3"
        case .logs: "doc.text.fill"
        }
    }
}
