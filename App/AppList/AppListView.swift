import SwiftUI
import iCleanerCore

struct AppListView: View {
    @Bindable var model: AppListModel
    let updates: UpdateModel
    let theme: Theme

    var body: some View {
        VStack(spacing: 0) {
            searchField
                .padding(.horizontal, 14)
                .padding(.bottom, 8)

            appList

            UpdateBanner(model: updates, theme: theme)

            footer
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
        }
        .padding(.top, 46)
        .background(theme.sidebar)
    }

    private var footer: some View {
        HStack {
            pageButton("Остатки", page: .orphans)

            Spacer()

            pageButton("История", page: .history)

            Spacer()

            pageButton("Настройки", page: .settings)
        }
    }

    private func pageButton(_ title: LocalizedStringKey, page: OpenPage) -> some View {
        Button(title) { model.toggle(page) }
            .buttonStyle(.plain)
            .foregroundStyle(model.page == page ? .primary : .secondary)
    }

    private var searchField: some View {
        TextField("Найти приложение", text: $model.query)
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .padding(.trailing, 26)
            .overlay(alignment: .trailing) { count.padding(.trailing, 12) }
            .background(.white.opacity(0.07), in: .rect(cornerRadius: 10))
    }

    private var count: some View {
        Text(model.installed.listed.count, format: .number)
            .font(.callout)
            .foregroundStyle(.secondary)
            .opacity(model.installed.listed.isEmpty ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityLabel("\(model.installed.listed.count) приложений")
    }

    private var appList: some View {
        List(selection: $model.highlighted) {
            ForEach(model.visibleApps) { app in
                AppRow(app: app, size: model.size(of: app))
                    .tag(app)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .tint(.white.opacity(0.15))
        .overlay { emptyState }
    }

    @ViewBuilder private var emptyState: some View {
        if model.isLoading && model.installed.listed.isEmpty {
            ProgressView().controlSize(.small)
        } else if model.visibleApps.isEmpty && !model.query.isEmpty {
            Text("Ничего не нашлось").foregroundStyle(.secondary)
        }
    }
}

private struct AppRow: View {
    let app: AppIdentity
    let size: ItemSize

    var body: some View {
        HStack(spacing: 11) {
            AppIcon(bundleURL: app.bundleURL, side: 30)

            Text(app.displayName)
                .fontWeight(.medium)
                .lineLimit(1)

            Spacer(minLength: 8)

            SizeLabel(size: size).foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
