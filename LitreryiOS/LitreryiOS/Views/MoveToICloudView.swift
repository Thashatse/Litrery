import CloudKit
import SwiftUI

/// Shown once, on the first launch of the iCloud version: copies every vehicle
/// out of Azure Cosmos DB into iCloud, then forgets the Azure key. Azure is only
/// read, so the old data stays there untouched as a backup.
struct MoveToICloudView: View {
    let endpoint: URL
    let target: CloudVehicleStore
    let onFinished: () -> Void

    @State private var savedKey = CosmosCredentials.masterKey()
    @State private var typedKey = ""
    @State private var isMoving = false
    @State private var errorMessage: String?
    @State private var result: ICloudMove.Result?
    @State private var iCloudAvailable: Bool?
    @State private var isConfirmingSkip = false

    private var keyToUse: String? {
        if let savedKey { return savedKey }
        let trimmed = typedKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "icloud.and.arrow.down")
                            .font(.system(size: 40))
                            .foregroundStyle(.tint)
                        Text("Litrery now keeps your vehicles in iCloud.")
                            .font(.headline)
                        Text("Move your vehicles and fill-ups across once. Your Azure database isn't changed or deleted, so it stays as a backup. After the move this device forgets the Azure key.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }

                if iCloudAvailable == false {
                    Section {
                        Label("You're not signed in to iCloud on this device. The move will still work, but your data will only be on this phone until you sign in (Settings → your name → iCloud).", systemImage: "exclamationmark.icloud")
                            .foregroundStyle(.orange)
                            .font(.subheadline)
                    }
                }

                if let result {
                    Section {
                        Label("Moved \(result.vehicles) vehicle\(result.vehicles == 1 ? "" : "s") and \(result.fillUps) fill-up\(result.fillUps == 1 ? "" : "s") to iCloud.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Button("Continue", action: onFinished)
                            .bold()
                    }
                } else {
                    if savedKey == nil {
                        Section {
                            SecureField("Primary key", text: $typedKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .privacySensitive()
                        } header: {
                            Text("Azure Cosmos DB primary key")
                        } footer: {
                            Text("Needed once to read your data from \(endpoint.host() ?? "Azure"). Find it in Azure Portal → your Cosmos account → Keys. It isn't stored.")
                        }
                    }

                    if let errorMessage {
                        Section {
                            Text(errorMessage).foregroundStyle(.red)
                        }
                    }

                    Section {
                        Button {
                            Task { await move() }
                        } label: {
                            HStack {
                                Text("Move to iCloud").bold()
                                if isMoving {
                                    Spacer()
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(keyToUse == nil || isMoving)

                        Button("Start fresh instead", role: .destructive) {
                            isConfirmingSkip = true
                        }
                        .disabled(isMoving)
                    }
                }
            }
            .navigationTitle("Move to iCloud")
            .confirmationDialog(
                "Start with no vehicles?",
                isPresented: $isConfirmingSkip,
                titleVisibility: .visible
            ) {
                Button("Start Fresh", role: .destructive) {
                    MoveFlag.shared.markDone()
                    onFinished()
                }
            } message: {
                Text("Nothing is copied from Azure and you won't be asked again. Your Azure data stays where it is.")
            }
            .task {
                let status = try? await CKContainer.default().accountStatus()
                iCloudAvailable = status == .available
            }
        }
    }

    private func move() async {
        guard let key = keyToUse, !isMoving else { return }
        guard Data(base64Encoded: key) != nil else {
            errorMessage = "That doesn't look like a Cosmos key. Copy the Primary Key from Azure Portal → your Cosmos account → Keys."
            return
        }
        isMoving = true
        errorMessage = nil
        defer { isMoving = false }

        let source = CosmosVehicleStore(endpoint: endpoint, masterKeyBase64: key)
        do {
            result = try await ICloudMove(source: source, target: target).run()
            savedKey = nil
        } catch CosmosError.http(let status, _) where status == 401 || status == 403 {
            // A saved key that Azure no longer accepts (e.g. rotated): ask for the
            // current one instead of retrying the dead one forever.
            savedKey = nil
            errorMessage = "Azure didn't accept that key. Paste the current Primary Key from Azure Portal → your Cosmos account → Keys."
        } catch is CosmosError {
            errorMessage = "Couldn't read your vehicles from Azure. Check your connection and try again."
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
