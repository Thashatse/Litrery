import Foundation
import SwiftData

/// Keeps vehicles in SwiftData, which syncs them to the user's private iCloud
/// database. Main-actor bound because it works through the container's main
/// context; the data set is a handful of vehicles, so that's never a bottleneck.
@MainActor
final class CloudVehicleStore: VehicleStore {
    let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init(container: ModelContainer) {
        self.container = container
    }

    /// The app's real store. `.automatic` uses the CloudKit container named in the
    /// entitlements, and quietly stays local-only if the build has none (for
    /// example an unsigned simulator build), rather than failing to open.
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([VehicleRecord.self, FuelLogRecord.self])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: inMemory ? .none : .automatic
        )
        return try ModelContainer(for: schema, configurations: configuration)
    }

    @MainActor func fetchVehicles() async throws -> [Vehicle] {
        let descriptor = FetchDescriptor<VehicleRecord>(sortBy: [SortDescriptor(\.createdAt), SortDescriptor(\.make)])
        return try context.fetch(descriptor).map(\.asVehicle)
    }

    func vehicleCount() throws -> Int {
        try context.fetchCount(FetchDescriptor<VehicleRecord>())
    }

    @discardableResult
    @MainActor func upsertVehicle(_ vehicle: Vehicle) async throws -> Vehicle {
        try write(vehicle)
        try context.save()
        return vehicle
    }

    /// Writes several vehicles in one save (used by the move from Azure).
    func insert(_ vehicles: [Vehicle]) throws {
        for vehicle in vehicles { try write(vehicle) }
        try context.save()
    }

    private func write(_ vehicle: Vehicle) throws {
        let id = vehicle.id
        let existing = try context.fetch(FetchDescriptor<VehicleRecord>(predicate: #Predicate { $0.legacyID == id })).first
        let record = existing ?? {
            let new = VehicleRecord(legacyID: id)
            context.insert(new)
            return new
        }()
        record.apply(vehicle)

        // Bring the log records in line with vehicle.logs: update matches, add new
        // ones, delete any the struct no longer has.
        var byID = Dictionary((record.logs ?? []).map { ($0.legacyID, $0) }, uniquingKeysWith: { first, _ in first })
        var logs: [FuelLogRecord] = []
        for log in vehicle.logs {
            let logRecord = byID.removeValue(forKey: log.id) ?? {
                let new = FuelLogRecord(legacyID: log.id)
                context.insert(new)
                return new
            }()
            logRecord.apply(log)
            logs.append(logRecord)
        }
        for orphan in byID.values { context.delete(orphan) }
        record.logs = logs
    }
}
