import SwiftUI

struct UpdateCard: View {
    @Bindable var model: UpdateModel
    let theme: Theme

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Проверять обновления").fontWeight(.medium)

                Text("При запуске и раз в день. Ставится только по кнопке.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 16)

            Button("Проверить сейчас", action: model.check).buttonStyle(.plain)

            Toggle("Проверять обновления", isOn: $model.checksAutomatically)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(theme.action)
        }
        .disabled(model.phase == .misplaced)
        .settingsCard()
    }
}
