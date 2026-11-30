import Foundation

struct Vehicle: Codable, Identifiable, Hashable, Sendable {
    var id: String = UUID().uuidString
    var vehicleIdentificationNumber: String = ""
    var engineNumber: String = ""
    var make: String = ""
    var model: String = ""
    var year: String = ""
    var color: String = ""
    var registrationNumber: String = ""
    var odometer: Int = 0
    /// The date printed on the licence disc. Drives the renewal reminders.
    var licenceExpiry: Date?
    /// A JPEG the user picked, already downscaled (see ImageDownscaler). Lives only
    /// in iCloud; the old Cosmos documents never had one, so it isn't in CodingKeys.
    var photo: Data?
    var logs: [FuelLog] = []

    enum CodingKeys: String, CodingKey {
        case id
        case vehicleIdentificationNumber = "VehicleIdentificationNumber"
        case engineNumber = "EngineNumber"
        case make = "Make"
        case model = "Model"
        case year = "Year"
        case color = "Color"
        case registrationNumber = "RegistrationNumber"
        case odometer = "Odometer"
        case licenceExpiry = "LicenceExpiry"
        case logs = "Logs"
    }
}
