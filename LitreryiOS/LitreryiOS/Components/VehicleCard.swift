import SwiftUI

/// One vehicle on the My Vehicles screen: a large photo with the name over it and
/// a strip of the numbers that matter most underneath.
struct VehicleCard: View {
    let vehicle: Vehicle
    var now: Date = .now

    private var reports: VehicleReports { VehicleReports(logs: vehicle.logs, now: now) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                VehiclePhotoView(photo: vehicle.photo, colorName: vehicle.color)
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)

                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicle.make.uppercased())
                        .font(.caption.weight(.heavy))
                        .tracking(1.5)
                        .opacity(0.85)
                    Text(vehicle.model)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(subtitle)
                        .font(.subheadline)
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 4)
                .padding(16)
            }
            .frame(height: 210)
            .overlay(alignment: .topTrailing) {
                if let expiry = vehicle.licenceExpiry {
                    let status = LicenceStatus(expiry: expiry, now: now)
                    Label(status.shortText, systemImage: "doc.text")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(status.level == .ok ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(status.tint), in: Capsule())
                        .foregroundStyle(status.level == .ok ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
                        .padding(12)
                }
            }

            HStack(spacing: 0) {
                metric(reports.averageConsumption.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "--", "L/100km", "gauge.with.dots.needle.50percent")
                Divider().frame(height: 28)
                metric(lastFillText, "last fill-up", "fuelpump")
                Divider().frame(height: 28)
                metric(vehicle.odometer == 0 ? "--" : vehicle.odometer.formatted(), "km", "speedometer")
            }
            .padding(.vertical, 12)
            .background(.background.secondary)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.quaternary))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        [vehicle.year, vehicle.registrationNumber].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var lastFillText: String {
        guard let last = vehicle.logs.map(\.date).max() else { return "--" }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: last), to: Calendar.current.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "Today"
        case 1: return "Yesterday"
        default: return "\(days)d ago"
        }
    }

    private func metric(_ value: String, _ caption: String, _ symbol: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.headline, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Label(caption, systemImage: symbol)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
