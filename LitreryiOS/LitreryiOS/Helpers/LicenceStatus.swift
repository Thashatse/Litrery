import SwiftUI

/// How close a vehicle's licence disc is to expiring, for chips and headers.
struct LicenceStatus: Equatable {
    let expiry: Date
    let daysLeft: Int

    init(expiry: Date, now: Date = .now, calendar: Calendar = .current) {
        self.expiry = expiry
        daysLeft = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)).day ?? 0
    }

    enum Level { case ok, soon, expired }

    var level: Level {
        if daysLeft < 0 { return .expired }
        if daysLeft <= 30 { return .soon }
        return .ok
    }

    var shortText: String {
        switch daysLeft {
        case ..<0: "Licence expired"
        case 0: "Licence due today"
        case 1: "Licence due tomorrow"
        case 2...60: "Licence in \(daysLeft) days"
        default: "Licence \(expiry.formatted(.dateTime.day().month(.abbreviated).year()))"
        }
    }

    var tint: Color {
        switch level {
        case .ok: .green
        case .soon: .orange
        case .expired: .red
        }
    }
}
