import Foundation
import Testing
@testable import LitreryiOS

@MainActor
struct ICloudMoveTests {
    private func makeTarget() throws -> CloudVehicleStore {
        CloudVehicleStore(container: try CloudVehicleStore.makeContainer(inMemory: true))
    }

    private func makeFlag() -> MoveFlag {
        MoveFlag(defaults: UserDefaults(suiteName: "ICloudMoveTests-\(UUID().uuidString)")!, useICloud: false)
    }

    @Test func copiesEveryVehicleAndFillUpThenForgetsKey() async throws {
        let source = MockVehicleStore()
        let target = try makeTarget()
        let flag = makeFlag()
        var forgot = 0

        let result = try await ICloudMove(source: source, target: target, flag: flag, forgetKey: { forgot += 1 }).run()

        let expected = try await source.fetchVehicles()
        let moved = try await target.fetchVehicles()
        #expect(result.vehicles == expected.count)
        #expect(result.fillUps == expected.reduce(0) { $0 + $1.logs.count })
        #expect(Set(moved.map(\.id)) == Set(expected.map(\.id)))
        for vehicle in expected {
            let copy = try #require(moved.first { $0.id == vehicle.id })
            #expect(copy.make == vehicle.make)
            #expect(copy.odometer == vehicle.odometer)
            #expect(copy.licenceExpiry == vehicle.licenceExpiry)
            #expect(copy.logs.sorted { $0.date < $1.date } == vehicle.logs.sorted { $0.date < $1.date })
        }
        #expect(forgot == 1)
        #expect(flag.isDone)
    }

    @Test func runningTwiceDoesNotDuplicate() async throws {
        let source = MockVehicleStore()
        let target = try makeTarget()
        _ = try await ICloudMove(source: source, target: target, flag: makeFlag(), forgetKey: {}).run()
        let second = try await ICloudMove(source: source, target: target, flag: makeFlag(), forgetKey: {}).run()
        #expect(second.alreadyInICloud == second.vehicles)
        #expect(try target.vehicleCount() == (try await source.fetchVehicles()).count)
    }

    @Test func failedReadKeepsKeyAndFlag() async throws {
        struct Offline: Error {}
        final class FailingSource: VehicleStore, @unchecked Sendable {
            func fetchVehicles() async throws -> [Vehicle] { throw Offline() }
            func upsertVehicle(_ vehicle: Vehicle) async throws -> Vehicle { vehicle }
        }
        let flag = makeFlag()
        var forgot = false
        await #expect(throws: Offline.self) {
            _ = try await ICloudMove(source: FailingSource(), target: try makeTarget(), flag: flag, forgetKey: { forgot = true }).run()
        }
        #expect(!forgot)
        #expect(!flag.isDone)
    }

    @Test func upsertUpdatesAndRemovesFillUps() async throws {
        let target = try makeTarget()
        var vehicle = MockVehicleStore.sampleVehicles[2]
        try await target.upsertVehicle(vehicle)

        vehicle.logs.removeFirst()
        vehicle.logs[0].costZar = 1
        vehicle.photo = Data([1, 2, 3])
        try await target.upsertVehicle(vehicle)

        let stored = try #require(try await target.fetchVehicles().first)
        #expect(stored.logs.count == 2)
        #expect(stored.logs.contains { $0.costZar == 1 })
        #expect(stored.photo == Data([1, 2, 3]))
        #expect(try target.vehicleCount() == 1)
    }
}
