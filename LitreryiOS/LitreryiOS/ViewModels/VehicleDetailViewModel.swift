import Foundation

@MainActor
@Observable
final class VehicleDetailViewModel {
    var vehicle: Vehicle
    let store: VehicleStore
    var errorMessage: String?

    init(vehicle: Vehicle, store: VehicleStore) {
        self.vehicle = vehicle
        self.store = store
    }

    var reports: VehicleReports { VehicleReports(logs: vehicle.logs) }

    var sortedLogs: [FuelLog] {
        vehicle.logs.sorted { $0.date > $1.date }
    }

    var averageConsumptionText: String {
        guard let avg = reports.averageConsumption else { return "--" }
        return avg.formatted(.number.precision(.fractionLength(1)))
    }

    var averageCostText: String {
        guard let avg = reports.averageCost else { return "--" }
        return "R\(avg.formatted(.number.precision(.fractionLength(0))))"
    }

    var totalFillUpsText: String {
        "\(vehicle.logs.count)"
    }

    var averageDaysBetweenFillsText: String {
        guard let avg = reports.averageDaysBetweenFills else { return "--" }
        return "\(avg.formatted(.number.precision(.fractionLength(1))))d"
    }

    /// Saves the reading the user typed after a fill-up. Returns false (with an
    /// error message) if it isn't a whole number.
    func correctOdometer(to text: String) async -> Bool {
        guard let km = DecimalInput.parseInteger(text) else {
            errorMessage = "Odometer \"\(text)\" isn't a whole number of kilometres."
            return false
        }
        guard km != vehicle.odometer else { return true }
        var updated = vehicle
        updated.odometer = km
        do {
            vehicle = try await store.upsertVehicle(updated)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
