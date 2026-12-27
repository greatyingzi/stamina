import Foundation

struct DurationOption: Identifiable, Hashable {
    let id: String
    let title: String
    let seconds: TimeInterval?

    var displayName: String { id == "indefinite" ? "Indefinite" : title }

    static let tenMinutes = DurationOption(id: "10m", title: "10m", seconds: 600)
    static let thirtyMinutes = DurationOption(id: "30m", title: "30m", seconds: 1800)
    static let oneHour = DurationOption(id: "1h", title: "1h", seconds: 3600)
    static let twoHours = DurationOption(id: "2h", title: "2h", seconds: 7200)
    static let fourHours = DurationOption(id: "4h", title: "4h", seconds: 14400)
    static let eightHours = DurationOption(id: "8h", title: "8h", seconds: 28800)
    static let indefinite = DurationOption(id: "indefinite", title: "∞", seconds: nil)

    static let presets: [DurationOption] = [tenMinutes, thirtyMinutes, oneHour, twoHours, fourHours, eightHours, indefinite]

    static func option(for id: String) -> DurationOption {
        presets.first(where: { $0.id == id }) ?? indefinite
    }

    static func formatCountdown(_ seconds: Int) -> String {
        let s = max(0, seconds)
        if s < 60 { return "\(s)s" }
        let minutes = s / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let remainingMinutes = minutes % 60
        if hours < 24 { return remainingMinutes == 0 ? "\(hours)h" : "\(hours)h \(remainingMinutes)m" }
        let days = hours / 24
        let remainingHours = hours % 24
        return remainingHours == 0 ? "\(days)d" : "\(days)d \(remainingHours)h"
    }
}
