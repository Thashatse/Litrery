import SwiftUI

/// The user's photo of the vehicle, filling its frame, or (with no photo yet) a
/// gradient in roughly the vehicle's colour with a car symbol.
struct VehiclePhotoView: View {
    let photo: Data?
    let colorName: String

    var body: some View {
        if let photo, let image = UIImage(data: photo) {
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
        } else {
            let tint = Self.tint(for: colorName)
            LinearGradient(colors: [tint.opacity(0.95), tint.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(alignment: .trailing) {
                    Image(systemName: "car.side.fill")
                        .font(.system(size: 88))
                        .foregroundStyle(.white.opacity(0.22))
                        .padding(.trailing, 20)
                }
        }
    }

    /// Light paint colours get a darker stand-in so white text stays readable.
    static func tint(for name: String) -> Color {
        let name = name.lowercased()
        let table: [(String, Color)] = [
            ("red", .red), ("maroon", Color(red: 0.5, green: 0.1, blue: 0.15)),
            ("orange", .orange), ("yellow", Color(red: 0.85, green: 0.65, blue: 0.1)),
            ("green", Color(red: 0.2, green: 0.45, blue: 0.3)), ("blue", .blue), ("navy", Color(red: 0.1, green: 0.15, blue: 0.4)),
            ("black", Color(white: 0.12)), ("grey", .gray), ("gray", .gray), ("silver", Color(white: 0.55)),
            ("white", Color(red: 0.45, green: 0.55, blue: 0.65)), ("brown", .brown), ("beige", Color(red: 0.6, green: 0.5, blue: 0.4)),
        ]
        return table.first { name.contains($0.0) }?.1 ?? .indigo
    }
}
