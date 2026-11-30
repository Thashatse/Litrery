import Foundation
import UserNotifications

/// Licence disc renewal reminders: 3 months, 1 month, 15 days, 1 week and 1 day
/// before the expiry date, each at 09:00.
@MainActor
protocol LicenceReminderScheduling {
    func requestPermissionIfNeeded() async
    /// Replaces every pending licence reminder with ones for these vehicles.
    func reschedule(for vehicles: [Vehicle]) async
}

struct LicenceReminder: Equatable {
    let identifier: String
    let fireDate: Date
    let title: String
    let body: String
}

@MainActor
final class LicenceReminderScheduler: LicenceReminderScheduling {
    static let shared = LicenceReminderScheduler()

    static let identifierPrefix = "licence-"
    static let hour = 9

    private static let leads: [(key: String, component: Calendar.Component, value: Int, text: String)] = [
        ("3months", .month, -3, "in 3 months"),
        ("1month", .month, -1, "in 1 month"),
        ("15days", .day, -15, "in 15 days"),
        ("1week", .day, -7, "in 1 week"),
        ("1day", .day, -1, "tomorrow"),
    ]

    /// The reminders still to come for one vehicle. Pure, so it's unit-tested
    /// without touching the notification centre.
    static func reminders(for vehicle: Vehicle, now: Date = .now, calendar: Calendar = .current) -> [LicenceReminder] {
        guard let expiry = vehicle.licenceExpiry else { return [] }
        let expiryDay = calendar.startOfDay(for: expiry)
        let name = [vehicle.make, vehicle.model].filter { !$0.isEmpty }.joined(separator: " ")
        let registration = vehicle.registrationNumber.isEmpty ? "" : " (\(vehicle.registrationNumber))"
        let dateText = expiry.formatted(.dateTime.day().month(.wide).year())

        return leads.compactMap { lead in
            guard let day = calendar.date(byAdding: lead.component, value: lead.value, to: expiryDay),
                  let fireDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day),
                  fireDate > now else { return nil }
            return LicenceReminder(
                identifier: "\(identifierPrefix)\(vehicle.id)-\(lead.key)",
                fireDate: fireDate,
                title: "Licence disc renewal",
                body: "The licence disc for your \(name)\(registration) expires \(lead.text), on \(dateText)."
            )
        }
    }

    func requestPermissionIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func reschedule(for vehicles: [Vehicle]) async {
        let center = UNUserNotificationCenter.current()
        let stale = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let calendar = Calendar.current
        for reminder in vehicles.flatMap({ Self.reminders(for: $0) }) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger))
        }
    }
}
