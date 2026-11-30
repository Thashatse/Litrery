import Charts
import SwiftUI

/// The vehicle's Dashboard tab: header, headline stats and the four reports.
struct DashboardView: View {
    let viewModel: VehicleDetailViewModel

    private var reports: VehicleReports { viewModel.reports }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                statsStrip
                ConsumptionReportCard(reports: reports)
                MonthlySpendReportCard(reports: reports)
                CostReportCard(reports: reports)
                YearSummaryReportCard(reports: reports)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var header: some View {
        let vehicle = viewModel.vehicle
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                VehiclePhotoView(photo: vehicle.photo, colorName: vehicle.color)
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicle.make.uppercased())
                        .font(.caption.weight(.heavy))
                        .tracking(1.5)
                        .opacity(0.85)
                    Text(vehicle.model)
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text([vehicle.year, vehicle.registrationNumber].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                .padding(16)
            }
            .frame(height: 170)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicle.odometer == 0 ? "--" : "\(vehicle.odometer.formatted()) km")
                        .font(.system(.headline, design: .rounded))
                    Text("odometer").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                if let expiry = vehicle.licenceExpiry {
                    let status = LicenceStatus(expiry: expiry)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(status.daysLeft < 0 ? "Expired" : status.daysLeft == 1 ? "1 day" : "\(status.daysLeft) days")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(status.level == .ok ? AnyShapeStyle(.primary) : AnyShapeStyle(status.tint))
                        Text("licence \(status.daysLeft < 0 ? "expired" : "expires") \(expiry.formatted(.dateTime.day().month(.abbreviated).year()))")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                } else {
                    Text("No licence date — tap Edit to add it")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var statsStrip: some View {
        HStack {
            StatTile(value: viewModel.averageConsumptionText, caption: "avg L/100km")
            StatTile(value: viewModel.averageCostText, caption: "avg cost")
            StatTile(value: viewModel.totalFillUpsText, caption: "fill-ups")
            StatTile(value: viewModel.averageDaysBetweenFillsText, caption: "avg days")
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}

// MARK: - Shared card chrome

struct ReportCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}

private struct NotEnoughData: View {
    let message: String
    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 80)
    }
}

private func rand(_ value: Double, decimals: Int = 0) -> String {
    "R\(value.formatted(.number.precision(.fractionLength(decimals))))"
}

private struct Figure: View {
    let value: String
    let caption: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.subheadline, design: .rounded, weight: .semibold))
            Text(caption).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Consumption trend

private struct ConsumptionReportCard: View {
    let reports: VehicleReports

    var body: some View {
        ReportCard(title: "Consumption", systemImage: "gauge.with.dots.needle.50percent") {
            let points = reports.consumptionPoints
            if points.count < 2 {
                NotEnoughData(message: "Log a couple of fill-ups with km and litres to see your trend.")
            } else {
                Chart {
                    ForEach(points) { point in
                        PointMark(x: .value("Date", point.date), y: .value("L/100km", point.value))
                            .foregroundStyle(.secondary)
                            .symbolSize(30)
                    }
                    ForEach(points) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Rolling average", point.rollingAverage))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(Color.accentColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartYAxisLabel("L/100km")
                .frame(height: 180)

                Text("Dots are each fill-up; the line is the average of the last \(VehicleReports.rollingWindow).")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                HStack {
                    if let best = reports.bestConsumption {
                        Figure(value: "\(best.value.formatted(.number.precision(.fractionLength(1)))) L/100km", caption: "best · \(best.date.formatted(.dateTime.day().month(.abbreviated).year()))")
                    }
                    if let worst = reports.worstConsumption {
                        Figure(value: "\(worst.value.formatted(.number.precision(.fractionLength(1)))) L/100km", caption: "worst · \(worst.date.formatted(.dateTime.day().month(.abbreviated).year()))")
                    }
                }
            }
        }
    }
}

// MARK: - Monthly spend

private struct MonthlySpendReportCard: View {
    let reports: VehicleReports
    @State private var selectedDate: Date?

    var body: some View {
        ReportCard(title: "Monthly spend", systemImage: "banknote") {
            let buckets = reports.monthlySpend
            HStack {
                Figure(value: rand(reports.spendThisMonth), caption: "this month")
                Figure(value: rand(reports.spendYearToDate), caption: "this year")
                Figure(value: rand(reports.spendLast12Months), caption: "last 12 months")
            }

            if buckets.allSatisfy({ $0.spend == 0 }) {
                NotEnoughData(message: "No fill-up costs in the last 12 months.")
            } else {
                let selected = selectedBucket(in: buckets)
                Chart(buckets) { bucket in
                    BarMark(x: .value("Month", bucket.month, unit: .month), y: .value("Spend", bucket.spend))
                        .foregroundStyle(bucket.month == selected?.month ? Color.accentColor : Color.accentColor.opacity(0.45))
                        .cornerRadius(4)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { _ in
                        AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel { if let v = value.as(Double.self) { Text(rand(v)) } }
                    }
                }
                .chartXSelection(value: $selectedDate)
                .frame(height: 180)

                if let selected {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(selected.month.formatted(.dateTime.month(.wide).year()))
                            .font(.subheadline.weight(.semibold))
                        HStack {
                            Figure(value: rand(selected.spend), caption: "spent")
                            Figure(value: "\(selected.litres.formatted(.number.precision(.fractionLength(0...1)))) L", caption: "litres")
                            Figure(value: "\(selected.kilometres.formatted(.number.precision(.fractionLength(0)))) km", caption: "driven")
                            Figure(value: "\(selected.fillUps)", caption: "fill-ups")
                        }
                    }
                    Text("Tap or drag across the bars to see another month.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// The month under the user's finger, else the latest month with spend.
    private func selectedBucket(in buckets: [VehicleReports.MonthBucket]) -> VehicleReports.MonthBucket? {
        if let selectedDate,
           let month = Calendar.current.dateInterval(of: .month, for: selectedDate)?.start,
           let bucket = buckets.first(where: { $0.month == month }) {
            return bucket
        }
        return buckets.last { $0.spend > 0 }
    }
}

// MARK: - Cost per km and price paid

private struct CostReportCard: View {
    let reports: VehicleReports

    private enum Metric: String, CaseIterable, Identifiable {
        case perLitre = "Price per litre"
        case perKm = "Cost per km"
        var id: Self { self }
    }

    @State private var metric: Metric = .perLitre

    var body: some View {
        ReportCard(title: "Cost & fuel price", systemImage: "chart.line.uptrend.xyaxis") {
            Picker("Metric", selection: $metric) {
                ForEach(Metric.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            let values: [(id: String, date: Date, value: Double)] = reports.costPoints.compactMap { point in
                let value = metric == .perLitre ? point.randPerLitre : point.randPerKm
                return value.map { (point.id, point.date, $0) }
            }

            if values.count < 2 {
                NotEnoughData(message: "Log a couple of fill-ups with cost and \(metric == .perLitre ? "litres" : "km") to see this.")
            } else {
                let decimals = 2
                Chart(values, id: \.id) { entry in
                    LineMark(x: .value("Date", entry.date), y: .value(metric.rawValue, entry.value))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(metric == .perLitre ? Color.orange : Color.teal)
                    PointMark(x: .value("Date", entry.date), y: .value(metric.rawValue, entry.value))
                        .foregroundStyle(metric == .perLitre ? Color.orange : Color.teal)
                        .symbolSize(20)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel { if let v = value.as(Double.self) { Text(rand(v, decimals: decimals)) } }
                    }
                }
                .frame(height: 170)

                let latest = values.last!.value
                let average = values.map(\.value).reduce(0, +) / Double(values.count)
                HStack {
                    Figure(value: rand(latest, decimals: decimals), caption: "last fill-up")
                    Figure(value: rand(average, decimals: decimals), caption: "average")
                    Figure(value: rand(values.map(\.value).max() ?? 0, decimals: decimals), caption: "highest")
                }
            }
        }
    }
}

// MARK: - Year summary

private struct YearSummaryReportCard: View {
    let reports: VehicleReports

    var body: some View {
        ReportCard(title: "Year summary", systemImage: "calendar") {
            let years = reports.yearSummaries
            if years.isEmpty {
                NotEnoughData(message: "No fill-ups yet.")
            } else {
                let currentYear = Calendar.current.component(.year, from: reports.now)
                VStack(spacing: 14) {
                    ForEach(years) { year in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(year.year == currentYear ? "\(String(year.year)) so far" : String(year.year))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(rand(year.spend))
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                // A part-year can't fairly be compared with a whole one.
                                if let change = year.spendChange, year.year != currentYear {
                                    Text("\(change >= 0 ? "▲" : "▼") \(abs(change).formatted(.percent.precision(.fractionLength(0))))")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(change >= 0 ? .red : .green)
                                }
                            }
                            HStack {
                                Figure(value: "\(year.kilometres.formatted(.number.precision(.fractionLength(0)))) km", caption: "driven")
                                Figure(value: "\(year.litres.formatted(.number.precision(.fractionLength(0)))) L", caption: "litres")
                                Figure(value: year.averageConsumption.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "--", caption: "L/100km")
                                Figure(value: "\(year.fillUps)", caption: "fill-ups")
                            }
                        }
                        if year.id != years.last?.id { Divider() }
                    }
                }
                Text("Arrows compare spend with the year before.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
