import SwiftUI

/// The vehicle's Fill-ups tab: every fill-up, newest first.
struct FillUpsListView: View {
    let viewModel: VehicleDetailViewModel

    var body: some View {
        if viewModel.sortedLogs.isEmpty {
            ContentUnavailableView("No Fill-ups Yet", systemImage: "fuelpump", description: Text("Tap Add Fill-up to log your first one."))
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.sortedLogs) { log in
                        FuelLogRow(log: log)
                    }
                }
                .padding(16)
            }
        }
    }
}
