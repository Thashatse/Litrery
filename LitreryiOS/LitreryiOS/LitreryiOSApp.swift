import SwiftData
import SwiftUI

@main
struct LitreryiOSApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Picks what to show: the vehicles (kept in iCloud), or, the first time this
/// version runs on a device that hasn't moved yet, the one-time move from Azure.
private struct RootView: View {
    private enum Phase {
        case ready(VehicleStore)
        case needsMove(endpoint: URL, target: CloudVehicleStore)
        case failed(String)
    }

    @State private var phase: Phase = RootView.initialPhase()

    var body: some View {
        switch phase {
        case .ready(let store):
            MainListView(store: store)
        case .needsMove(let endpoint, let target):
            MoveToICloudView(endpoint: endpoint, target: target) {
                phase = .ready(target)
            }
        case .failed(let message):
            ContentUnavailableView("Couldn't Open Your Data", systemImage: "exclamationmark.icloud", description: Text(message))
        }
    }

    private static func initialPhase() -> Phase {
        #if DEBUG
        // Launch with `-useMockStore` to exercise the UI against sample data
        // without touching iCloud or Azure.
        if ProcessInfo.processInfo.arguments.contains("-useMockStore") {
            return .ready(MockVehicleStore())
        }
        #endif

        let store: CloudVehicleStore
        do {
            store = CloudVehicleStore(container: try CloudVehicleStore.makeContainer())
        } catch {
            return .failed("The vehicle database couldn't be opened: \(error.localizedDescription)")
        }

        // Moved already (here, or on another device / before a reinstall), or the
        // data is already here: straight to the vehicles. A build without a Cosmos
        // endpoint has nothing to move from.
        if MoveFlag.shared.isDone || ((try? store.vehicleCount()) ?? 0) > 0 {
            return .ready(store)
        }
        guard let endpoint = CosmosCredentials.endpoint() else { return .ready(store) }
        return .needsMove(endpoint: endpoint, target: store)
    }
}
