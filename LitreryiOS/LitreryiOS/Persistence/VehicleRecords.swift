import Foundation
import SwiftData

// The iCloud copy of the data. SwiftData mirrors these into the user's private
// CloudKit database, which puts rules on the schema: every attribute needs a
// default or must be optional, nothing can be marked unique, and relationships
// must be optional with an inverse. Hence `legacyID` instead of a unique `id`.
//
// The rest of the app keeps working with the plain `Vehicle` / `FuelLog` structs;
// CloudVehicleStore converts between the two.

@Model
final class VehicleRecord {
    /// The `Vehicle.id` (for moved vehicles, the original Cosmos document id).
    var legacyID: String = UUID().uuidString
    var vehicleIdentificationNumber: String = ""
    var engineNumber: String = ""
    var make: String = ""
    var model: String = ""
    var year: String = ""
    var color: String = ""
    var registrationNumber: String = ""
    var odometer: Int = 0
    var licenceExpiry: Date?
    @Attribute(.externalStorage) var photo: Data?
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \FuelLogRecord.vehicle)
    var logs: [FuelLogRecord]? = []

    init(legacyID: String) {
        self.legacyID = legacyID
    }
}

@Model
final class FuelLogRecord {
    var legacyID: String = UUID().uuidString
    var date: Date = Date()
    var kilometresDriven: Double?
    var litres: Double?
    var costZar: Double?
    var lPer100Km: Double?
    var barsRemaining: Int?
    var notes: String?
    var vehicle: VehicleRecord?

    init(legacyID: String) {
        self.legacyID = legacyID
    }
}

extension VehicleRecord {
    func apply(_ vehicle: Vehicle) {
        vehicleIdentificationNumber = vehicle.vehicleIdentificationNumber
        engineNumber = vehicle.engineNumber
        make = vehicle.make
        model = vehicle.model
        year = vehicle.year
        color = vehicle.color
        registrationNumber = vehicle.registrationNumber
        odometer = vehicle.odometer
        licenceExpiry = vehicle.licenceExpiry
        if photo != vehicle.photo { photo = vehicle.photo }
    }

    var asVehicle: Vehicle {
        Vehicle(
            id: legacyID,
            vehicleIdentificationNumber: vehicleIdentificationNumber,
            engineNumber: engineNumber,
            make: make,
            model: model,
            year: year,
            color: color,
            registrationNumber: registrationNumber,
            odometer: odometer,
            licenceExpiry: licenceExpiry,
            photo: photo,
            logs: (logs ?? []).map(\.asFuelLog).sorted { $0.date < $1.date }
        )
    }
}

extension FuelLogRecord {
    func apply(_ log: FuelLog) {
        date = log.date
        kilometresDriven = log.kilometresDriven
        litres = log.litres
        costZar = log.costZar
        lPer100Km = log.lPer100Km
        barsRemaining = log.barsRemaining
        notes = log.notes
    }

    var asFuelLog: FuelLog {
        FuelLog(
            id: legacyID,
            date: date,
            kilometresDriven: kilometresDriven,
            litres: litres,
            costZar: costZar,
            lPer100Km: lPer100Km,
            barsRemaining: barsRemaining,
            notes: notes
        )
    }
}
