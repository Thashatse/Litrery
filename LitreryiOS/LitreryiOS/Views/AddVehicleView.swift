import PhotosUI
import SwiftUI

/// Add Vehicle, or Edit Vehicle when the view model was given a vehicle.
struct AddVehicleView: View {
    @State private var viewModel: AddVehicleViewModel
    @State private var pickedPhoto: PhotosPickerItem?
    var onSave: (Vehicle) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss

    init(viewModel: AddVehicleViewModel, onSave: @escaping (Vehicle) -> Void = { _ in }) {
        _viewModel = State(initialValue: viewModel)
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section {
                photoSection
            }

            Section {
                LabeledTextField(title: "Make", placeholder: "e.g. Suzuki", text: $viewModel.make)
                LabeledTextField(title: "Model", placeholder: "e.g. Jimny", text: $viewModel.model)
                LabeledTextField(title: "Year", placeholder: "e.g. 2025", text: $viewModel.year, keyboardType: .numberPad)
                LabeledTextField(title: "Color", placeholder: "e.g. White", text: $viewModel.color)
                LabeledTextField(title: "Registration number", placeholder: "e.g. CA 123-456", text: $viewModel.registrationNumber, autocapitalization: .characters)
                LabeledTextField(title: "VIN", placeholder: "Vehicle identification number", text: $viewModel.vin, autocapitalization: .characters)
                LabeledIntegerField(title: "Odometer (km)", placeholder: "e.g. 15000", text: $viewModel.odometerText)
            }

            Section {
                Toggle("Licence disc expiry", isOn: $viewModel.hasLicenceExpiry.animation())
                if viewModel.hasLicenceExpiry {
                    DatePicker("Expires", selection: $viewModel.licenceExpiry, displayedComponents: .date)
                }
            } footer: {
                Text("You'll get a reminder 3 months, 1 month, 15 days, 1 week and 1 day before it expires.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(viewModel.isEditing ? "Edit Vehicle" : "Add Vehicle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Task {
                        if let saved = await viewModel.save() {
                            onSave(saved)
                            dismiss()
                        }
                    }
                }
                .disabled(viewModel.isSaving)
            }
        }
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    viewModel.setPhoto(from: data)
                }
                pickedPhoto = nil
            }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var photoSection: some View {
        VStack(spacing: 12) {
            VehiclePhotoView(photo: viewModel.photo, colorName: viewModel.color)
                .frame(height: 170)
                .clipShape(RoundedRectangle(cornerRadius: 14))

            let pickerTitle = viewModel.photo == nil ? "Add Photo" : "Change Photo"
            HStack {
                PhotosPicker(selection: $pickedPhoto, matching: .images) {
                    Label(pickerTitle, systemImage: "photo")
                }
                if viewModel.photo != nil {
                    Spacer()
                    Button("Remove", role: .destructive) { viewModel.photo = nil }
                }
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

#Preview("Add") {
    NavigationStack {
        AddVehicleView(viewModel: AddVehicleViewModel(store: MockVehicleStore()))
    }
}

#Preview("Edit") {
    NavigationStack {
        AddVehicleView(viewModel: AddVehicleViewModel(store: MockVehicleStore(), editing: MockVehicleStore.sampleVehicles[2]))
    }
}
