import SwiftUI

/// Fans module panel: core only (live RPM/mode, Auto, manual target RPM).
struct FanPanelView: View {
    @ObservedObject var model: FanModule
    var onInstallHelper: () -> Void
    var helperNeedsUpdate: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FanTelemetryTiles(
                fans: model.fans,
                manual: model.mode == .manual,
                emptyText: model.helperReady ? "Reading fans…" : "Fan data unavailable"
            )
            FanModeRow(model: model)
            FanTargetCard(model: model)
            if !model.helperReady {
                if !helperNeedsUpdate {
                    StaminaNotice(
                        text: model.helperMessage ?? "Helper update needed",
                        actionTitle: "Install helper…",
                        action: onInstallHelper
                    )
                }
            } else if let error = model.errorMessage, !error.isEmpty {
                StaminaNotice(text: error, tint: .staminaError)
            }
        }
    }
}
