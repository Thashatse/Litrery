import Foundation

@MainActor
@Observable
final class MainListViewModel {
    private(set) var vehicles: [Vehicle] = []
    private(set) var isLoading = false
    var errorMessage: String?

    private let store: VehicleStore
    private let reminders: LicenceReminderScheduling

    init(store: VehicleStore, reminders: LicenceReminderScheduling = LicenceReminderScheduler.shared) {
        self.store = store
        self.reminders = reminders
    }

    func loadVehicles() async {
        isLoading = true
        defer { isLoading = false }
        do {
            vehicles = try await store.fetchVehicles()
        } catch {
            errorMessage = "An error occurred loading vehicles, please try again later."
            return
        }
        // Every load, so licence dates that arrived from another device through
        // iCloud get reminders here too.
        await reminders.reschedule(for: vehicles)
    }
}
