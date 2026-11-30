import SwiftUI

/// A vehicle, with standard bottom tabs: Dashboard (reports) and Fill-ups.
struct VehicleDetailView: View {
    private enum Tab: Hashable { case dashboard, fillUps }

    @State private var viewModel: VehicleDetailViewModel
    @State private var tab: Tab = .dashboard
    @State private var isPresentingAddLog = false
    @State private var isPresentingEdit = false
    @State private var savedFillUp = false
    @State private var isPromptingOdometer = false
    @State private var odometerText = ""

    init(viewModel: VehicleDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        TabView(selection: $tab) {
            DashboardView(viewModel: viewModel)
                .tabItem { Label("Dashboard", systemImage: "chart.bar.xaxis") }
                .tag(Tab.dashboard)
            FillUpsListView(viewModel: viewModel)
                .tabItem { Label("Fill-ups", systemImage: "fuelpump") }
                .tag(Tab.fillUps)
        }
        .navigationTitle(viewModel.vehicle.model)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { isPresentingEdit = true }
            }
            // Logging a fill-up is this screen's main job, so it keeps the blue,
            // filled look it had as the old full-width bottom button.
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isPresentingAddLog = true
                } label: {
                    // An HStack rather than a Label: toolbars shrink a Label to just
                    // its icon, and this button should say what it does.
                    HStack(spacing: 6) {
                        Image(systemName: "fuelpump.fill")
                        Text("Add Fill-up")
                    }
                    .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
        }
        .sheet(isPresented: $isPresentingAddLog, onDismiss: promptForOdometerIfSaved) {
            NavigationStack {
                AddFuelLogView(
                    viewModel: AddFuelLogViewModel(vehicle: viewModel.vehicle, store: viewModel.store),
                    onSave: { updated in
                        viewModel.vehicle = updated
                        savedFillUp = true
                    }
                )
            }
        }
        .sheet(isPresented: $isPresentingEdit) {
            NavigationStack {
                AddVehicleView(
                    viewModel: AddVehicleViewModel(store: viewModel.store, editing: viewModel.vehicle),
                    onSave: { viewModel.vehicle = $0 }
                )
            }
        }
        .alert("Check your odometer", isPresented: $isPromptingOdometer) {
            TextField("Odometer (km)", text: $odometerText)
                .keyboardType(.numberPad)
            Button("Keep \(viewModel.vehicle.odometer.formatted()) km", role: .cancel) {}
            Button("Update") {
                let text = odometerText
                Task { _ = await viewModel.correctOdometer(to: text) }
            }
        } message: {
            Text("We've added this fill-up's kilometres. If your dashboard shows a different reading, enter it here.")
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

    /// Runs once the Add Fill-up sheet has fully closed, so the alert isn't
    /// presented on top of a sheet that's still animating away.
    private func promptForOdometerIfSaved() {
        guard savedFillUp else { return }
        savedFillUp = false
        odometerText = String(viewModel.vehicle.odometer)
        isPromptingOdometer = true
    }
}

#Preview("Many logs") {
    NavigationStack {
        VehicleDetailView(viewModel: VehicleDetailViewModel(vehicle: MockVehicleStore.sampleVehicles[2], store: MockVehicleStore()))
    }
}

#Preview("One log") {
    NavigationStack {
        VehicleDetailView(viewModel: VehicleDetailViewModel(vehicle: MockVehicleStore.sampleVehicles[1], store: MockVehicleStore()))
    }
}

#Preview("No logs") {
    NavigationStack {
        VehicleDetailView(viewModel: VehicleDetailViewModel(vehicle: MockVehicleStore.sampleVehicles[0], store: MockVehicleStore()))
    }
}
