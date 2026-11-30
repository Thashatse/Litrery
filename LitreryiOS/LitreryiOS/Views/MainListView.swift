import Combine
import CoreData
import SwiftUI

struct MainListView: View {
    let store: VehicleStore
    @State private var viewModel: MainListViewModel
    @State private var isPresentingAddVehicle = false
    @Environment(\.scenePhase) private var scenePhase

    init(store: VehicleStore) {
        self.store = store
        _viewModel = State(initialValue: MainListViewModel(store: store))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && viewModel.vehicles.isEmpty {
                    ProgressView()
                } else if viewModel.vehicles.isEmpty {
                    ContentUnavailableView {
                        Label("No Vehicles Yet", systemImage: "car.fill")
                    } description: {
                        Text("Add your first vehicle to start tracking fill-ups.")
                    } actions: {
                        Button("Add Vehicle") { isPresentingAddVehicle = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 20) {
                            ForEach(viewModel.vehicles) { vehicle in
                                NavigationLink(value: vehicle) {
                                    VehicleCard(vehicle: vehicle)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("My Vehicles")
            .navigationDestination(for: Vehicle.self) { vehicle in
                VehicleDetailView(viewModel: VehicleDetailViewModel(vehicle: vehicle, store: store))
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingAddVehicle = true
                    } label: {
                        Label("Add Vehicle", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingAddVehicle, onDismiss: {
                Task { await viewModel.loadVehicles() }
            }) {
                NavigationStack {
                    AddVehicleView(viewModel: AddVehicleViewModel(store: store))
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
            // MAUI's OnAppearing fires on every appearance, including "back from
            // detail" — .task would NOT re-run in that case since it's tied to view
            // identity, not the appear/disappear cycle. .onAppear is the correct match.
            .onAppear {
                Task { await viewModel.loadVehicles() }
            }
            .refreshable {
                await viewModel.loadVehicles()
            }
            // Pick up changes iCloud brought in from another device.
            .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange).debounce(for: .seconds(1), scheduler: RunLoop.main)) { _ in
                Task { await viewModel.loadVehicles() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await viewModel.loadVehicles() } }
            }
        }
    }
}

#Preview {
    MainListView(store: MockVehicleStore())
}

#Preview("Empty") {
    MainListView(store: MockVehicleStore(vehicles: []))
}
