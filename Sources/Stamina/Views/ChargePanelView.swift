import SwiftUI

/// Charging module panel: core only (limit toggle + 85/80 band + status).
struct ChargePanelView: View {
    @ObservedObject var model: ChargeModule
    var onInstallHelper: () -> Void
    var helperNeedsUpdate: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ChargeStatusHero(model: model)
            StaminaToggleRow(
                icon: "bolt.fill",
                title: "Limit charging",
                detail: model.enabled ? "Keep the battery in a healthy band." : "Charging normally.",
                label: "Limit charging",
                isOn: Binding(get: { model.enabled }, set: { model.setEnabled($0) })
            )
            ChargeWindowCard(model: model)
            if model.alDenteRunning {
                StaminaNotice(text: "AlDente is running — turn off its charge limit or quit it. Only one app should control charging.")
            }
            if !model.helperReady {
                if !helperNeedsUpdate {
                    StaminaNotice(
                        text: model.helperMessage ?? "Helper update needed",
                        actionTitle: "Install helper…",
                        action: onInstallHelper
                    )
                }
            } else if let message = model.helperMessage, !message.isEmpty {
                StaminaNotice(text: message, tint: .staminaError)
            }
        }
    }
}
