import Foundation

/// The one-time hand-over from Azure Cosmos DB to iCloud.
///
/// Azure is only ever READ here: the source's `fetchVehicles` is the one call
/// made, so nothing in Cosmos is changed or deleted and it stays as a backup.
@MainActor
struct ICloudMove {
    let source: VehicleStore
    let target: CloudVehicleStore
    var flag: MoveFlag = .shared
    var forgetKey: () -> Void = { CosmosCredentials.forgetMasterKey() }

    struct Result: Equatable {
        var vehicles: Int
        var fillUps: Int
        var alreadyInICloud: Int
    }

    enum MoveError: LocalizedError {
        case verificationFailed(missing: Int)
        var errorDescription: String? {
            switch self {
            case .verificationFailed(let missing):
                "\(missing) vehicle(s) didn't arrive in iCloud. Nothing was removed; try again."
            }
        }
    }

    func run() async throws -> Result {
        let vehicles = try await source.fetchVehicles()

        // Skip anything already copied (a retry, or a second device that synced
        // first) so the move never creates duplicates.
        let existingIDs = Set(try await target.fetchVehicles().map(\.id))
        let toCopy = vehicles.filter { !existingIDs.contains($0.id) }
        try target.insert(toCopy)

        let nowInICloud = Set(try await target.fetchVehicles().map(\.id))
        let missing = vehicles.filter { !nowInICloud.contains($0.id) }.count
        guard missing == 0 else { throw MoveError.verificationFailed(missing: missing) }

        // Only once everything is safely in iCloud: drop the Azure key and remember
        // the move happened, so the prompt never comes back.
        forgetKey()
        flag.markDone()
        return Result(
            vehicles: vehicles.count,
            fillUps: vehicles.reduce(0) { $0 + $1.logs.count },
            alreadyInICloud: vehicles.count - toCopy.count
        )
    }
}

/// Whether the move to iCloud has happened. Kept on this device and in iCloud
/// key-value storage, so a reinstall or the user's other devices don't offer to
/// move (and duplicate) the data again.
struct MoveFlag: Sendable {
    static let shared = MoveFlag(defaults: .standard, useICloud: true)

    private static let key = "movedToICloud"
    nonisolated(unsafe) let defaults: UserDefaults
    let useICloud: Bool

    var isDone: Bool {
        if defaults.bool(forKey: Self.key) { return true }
        guard useICloud else { return false }
        NSUbiquitousKeyValueStore.default.synchronize()
        return NSUbiquitousKeyValueStore.default.bool(forKey: Self.key)
    }

    func markDone() {
        defaults.set(true, forKey: Self.key)
        guard useICloud else { return }
        NSUbiquitousKeyValueStore.default.set(true, forKey: Self.key)
        NSUbiquitousKeyValueStore.default.synchronize()
    }
}
