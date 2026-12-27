import SwiftUI
import iCleanerCore

struct FailureList: View {
    let title: LocalizedStringKey
    let failures: [URL: TrashError]

    var body: some View {
        FileList(title: title, urls: Array(failures.keys)) { url in
            failures[url].map(RemovalText.reason)
        }
    }
}

struct FileList: View {
    let title: LocalizedStringKey
    let urls: [URL]
    var note: (URL) -> LocalizedStringResource? = { _ in nil }

    private var sortedURLs: [URL] { urls.sorted { $0.path < $1.path } }

    var body: some View {
        if !urls.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).fontWeight(.semibold)

                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(sortedURLs, id: \.self) { url in
                            row(url)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
        }
    }

    private func row(_ url: URL) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(LeftoverText.path(of: url))
                .lineLimit(1)
                .truncationMode(.middle)

            if let text = note(url) {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
