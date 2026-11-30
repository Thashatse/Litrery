import Foundation
import Testing
@testable import LitreryiOS

@MainActor
struct LicenceReminderTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Africa/Johannesburg")!
        return c
    }()

    private func vehicle(expiring expiry: Date?) -> Vehicle {
        var v = Vehicle(id: "v1")
        v.make = "Suzuki"; v.model = "Jimny"; v.registrationNumber = "CA 222-222"
        v.licenceExpiry = expiry
        return v
    }

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    @Test func fiveRemindersAtNineAM() {
        let reminders = LicenceReminderScheduler.reminders(
            for: vehicle(expiring: day(2027, 6, 30)), now: day(2026, 11, 29), calendar: calendar)
        #expect(reminders.map(\.fireDate) == [
            day(2027, 3, 30, hour: 9),  // 3 months
            day(2027, 5, 30, hour: 9),  // 1 month
            day(2027, 6, 15, hour: 9),  // 15 days
            day(2027, 6, 23, hour: 9),  // 1 week
            day(2027, 6, 29, hour: 9),  // 1 day
        ])
        #expect(reminders.map(\.identifier) == ["licence-v1-3months", "licence-v1-1month", "licence-v1-15days", "licence-v1-1week", "licence-v1-1day"])
        #expect(reminders.last?.body.contains("Suzuki Jimny (CA 222-222) expires tomorrow") == true)
    }

    @Test func pastRemindersAreSkipped() {
        // Expiry in 10 days: only the 1 week and 1 day reminders are still ahead.
        let reminders = LicenceReminderScheduler.reminders(
            for: vehicle(expiring: day(2026, 12, 9)), now: day(2026, 11, 29, hour: 10), calendar: calendar)
        #expect(reminders.map(\.identifier) == ["licence-v1-1week", "licence-v1-1day"])
    }

    @Test func noExpiryNoReminders() {
        #expect(LicenceReminderScheduler.reminders(for: vehicle(expiring: nil), calendar: calendar).isEmpty)
    }
}
