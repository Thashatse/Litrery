import Foundation

/// Backs both Add Vehicle and Edit Vehicle. Editing keeps the vehicle's id and
/// fill-ups and only replaces the fields on this form.
@MainActor
@Observable
final class AddVehicleViewModel {
    var make = ""
    var model = ""
    var year = ""
    var color = ""
    var registrationNumber = ""
    var vin = ""
    var odometerText = ""
    var hasLicenceExpiry = false
    var licenceExpiry: Date = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
    var photo: Data?

    var errorMessage: String?
    private(set) var isSaving = false

    private let store: VehicleStore
    private let existing: Vehicle?
    private let reminders: LicenceReminderScheduling

    var isEditing: Bool { existing != nil }

    init(store: VehicleStore, editing vehicle: Vehicle? = nil, reminders: LicenceReminderScheduling = LicenceReminderScheduler.shared) {
        self.store = store
        self.existing = vehicle
        self.reminders = reminders
        if let vehicle {
            make = vehicle.make
            model = vehicle.model
            year = vehicle.year
            color = vehicle.color
            registrationNumber = vehicle.registrationNumber
            vin = vehicle.vehicleIdentificationNumber
            odometerText = vehicle.odometer == 0 ? "" : String(vehicle.odometer)
            if let expiry = vehicle.licenceExpiry {
                hasLicenceExpiry = true
                licenceExpiry = expiry
            }
            photo = vehicle.photo
        }
    }

    /// Takes the raw bytes from the photo picker and keeps a downscaled JPEG.
    func setPhoto(from data: Data) {
        guard let jpeg = ImageDownscaler.jpegData(from: data) else {
            errorMessage = "That photo couldn't be read. Try a different one."
            return
        }
        photo = jpeg
    }

    func save() async -> Vehicle? {
        let make = make.trimmingCharacters(in: .whitespaces)
        let model = model.trimmingCharacters(in: .whitespaces)
        let vin = vin.trimmingCharacters(in: .whitespaces)

        guard !make.isEmpty, !model.isEmpty, !vin.isEmpty else {
            // Fixed wording vs. the source app, which required VIN in code but only
            // said "Make and model are required" in the alert.
            errorMessage = "Make, model, and VIN are required."
            return nil
        }

        let trimmedOdometer = odometerText.trimmingCharacters(in: .whitespaces)
        let odometerKm = DecimalInput.parseInteger(trimmedOdometer)
        guard trimmedOdometer.isEmpty || odometerKm != nil else {
            errorMessage = "Odometer \"\(odometerText)\" isn't a whole number of kilometres."
            return nil
        }

        var vehicle = existing ?? Vehicle()
        vehicle.vehicleIdentificationNumber = vin
        vehicle.make = make
        vehicle.model = model
        vehicle.year = year.trimmingCharacters(in: .whitespaces)
        vehicle.color = color.trimmingCharacters(in: .whitespaces)
        vehicle.registrationNumber = registrationNumber.trimmingCharacters(in: .whitespaces)
        vehicle.odometer = odometerKm ?? 0
        vehicle.licenceExpiry = hasLicenceExpiry ? licenceExpiry : nil
        vehicle.photo = photo

        isSaving = true
        defer { isSaving = false }
        do {
            let saved = try await store.upsertVehicle(vehicle)
            if saved.licenceExpiry != nil {
                await reminders.requestPermissionIfNeeded()
            }
            await reminders.reschedule(for: try await store.fetchVehicles())
            return saved
        } catch {
            errorMessage = isEditing ? "Failed to save vehicle." : "Failed to create vehicle."
            return nil
        }
    }
}
