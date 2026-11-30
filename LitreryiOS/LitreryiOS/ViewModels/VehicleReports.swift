import Foundation

/// Everything the Dashboard shows, worked out from a vehicle's fill-ups. Pure and
/// value-typed so it's unit-tested directly. Fill-ups missing a value a figure
/// needs (some historical imports are partial) are left out of that figure only.
struct VehicleReports {
    let logs: [FuelLog]          // oldest first
    let now: Date
    let calendar: Calendar

    init(logs: [FuelLog], now: Date = .now, calendar: Calendar = .current) {
        self.logs = logs.sorted { $0.date < $1.date }
        self.now = now
        self.calendar = calendar
    }

    // MARK: Headline numbers

    /// Total litres ÷ total km, so a long trip counts for more than a short one
    /// (averaging each fill-up's own L/100km would weight them equally).
    var averageConsumption: Double? {
        let pairs = logs.compactMap { log -> (km: Double, litres: Double)? in
            guard let km = log.kilometresDriven, km > 0, let litres = log.litres else { return nil }
            return (km, litres)
        }
        let km = pairs.reduce(0) { $0 + $1.km }
        guard km > 0 else { return nil }
        return pairs.reduce(0) { $0 + $1.litres } / km * 100
    }

    var averageCost: Double? {
        let costs = logs.compactMap(\.costZar)
        return costs.isEmpty ? nil : costs.reduce(0, +) / Double(costs.count)
    }

    var fillUpCount: Int { logs.count }

    var averageDaysBetweenFills: Double? {
        guard logs.count >= 2 else { return nil }
        let gaps = zip(logs, logs.dropFirst()).map { $1.date.timeIntervalSince($0.date) / 86_400 }
        return gaps.reduce(0, +) / Double(gaps.count)
    }

    // MARK: Consumption trend

    struct ConsumptionPoint: Identifiable, Equatable {
        let id: String
        let date: Date
        let value: Double
        /// Mean of this and up to the previous four fill-ups.
        let rollingAverage: Double
    }

    static let rollingWindow = 5

    var consumptionPoints: [ConsumptionPoint] {
        let values = logs.compactMap { log -> (FuelLog, Double)? in
            if let value = log.lPer100Km, value > 0 { return (log, value) }
            if let km = log.kilometresDriven, km > 0, let litres = log.litres { return (log, litres / km * 100) }
            return nil
        }
        return values.enumerated().map { index, entry in
            let window = values[max(0, index - Self.rollingWindow + 1)...index].map(\.1)
            return ConsumptionPoint(id: entry.0.id, date: entry.0.date, value: entry.1, rollingAverage: window.reduce(0, +) / Double(window.count))
        }
    }

    var bestConsumption: ConsumptionPoint? { consumptionPoints.min { $0.value < $1.value } }
    var worstConsumption: ConsumptionPoint? { consumptionPoints.max { $0.value < $1.value } }

    // MARK: Monthly spend

    struct MonthBucket: Identifiable, Equatable {
        var id: Date { month }
        let month: Date       // first day of the month
        var spend: Double = 0
        var litres: Double = 0
        var kilometres: Double = 0
        var fillUps: Int = 0
    }

    /// The last 12 calendar months including this one, oldest first; months with
    /// no fill-ups are included as zero so the chart has no gaps.
    var monthlySpend: [MonthBucket] {
        guard let thisMonth = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        var buckets = (0..<12).reversed().compactMap { offset in
            calendar.date(byAdding: .month, value: -offset, to: thisMonth).map { MonthBucket(month: $0) }
        }
        for log in logs {
            guard let month = calendar.dateInterval(of: .month, for: log.date)?.start,
                  let index = buckets.firstIndex(where: { $0.month == month }) else { continue }
            buckets[index].spend += log.costZar ?? 0
            buckets[index].litres += log.litres ?? 0
            buckets[index].kilometres += log.kilometresDriven ?? 0
            buckets[index].fillUps += 1
        }
        return buckets
    }

    var spendThisMonth: Double { spend(in: calendar.dateInterval(of: .month, for: now)) }
    var spendYearToDate: Double { spend(in: calendar.dateInterval(of: .year, for: now)) }
    var spendLast12Months: Double { monthlySpend.reduce(0) { $0 + $1.spend } }

    private func spend(in interval: DateInterval?) -> Double {
        guard let interval else { return 0 }
        return logs.filter { interval.contains($0.date) && $0.date < interval.end }.compactMap(\.costZar).reduce(0, +)
    }

    // MARK: Cost per km and price paid

    struct CostPoint: Identifiable, Equatable {
        let id: String
        let date: Date
        let randPerKm: Double?
        let randPerLitre: Double?
    }

    var costPoints: [CostPoint] {
        logs.compactMap { log in
            guard let cost = log.costZar, cost > 0 else { return nil }
            let perKm = log.kilometresDriven.flatMap { $0 > 0 ? cost / $0 : nil }
            let perLitre = log.litres.flatMap { $0 > 0 ? cost / $0 : nil }
            guard perKm != nil || perLitre != nil else { return nil }
            return CostPoint(id: log.id, date: log.date, randPerKm: perKm, randPerLitre: perLitre)
        }
    }

    // MARK: Year summary

    struct YearSummary: Identifiable, Equatable {
        var id: Int { year }
        let year: Int
        var spend: Double = 0
        var kilometres: Double = 0
        var litres: Double = 0
        var fillUps: Int = 0
        /// Total litres ÷ total km over fill-ups that have both.
        var averageConsumption: Double?
        /// Change in spend vs the year before, as a fraction (0.12 = 12% more).
        var spendChange: Double?
    }

    /// Newest year first.
    var yearSummaries: [YearSummary] {
        let byYear = Dictionary(grouping: logs) { calendar.component(.year, from: $0.date) }
        var summaries = byYear.keys.sorted().map { year in
            let yearLogs = byYear[year] ?? []
            return YearSummary(
                year: year,
                spend: yearLogs.compactMap(\.costZar).reduce(0, +),
                kilometres: yearLogs.compactMap(\.kilometresDriven).reduce(0, +),
                litres: yearLogs.compactMap(\.litres).reduce(0, +),
                fillUps: yearLogs.count,
                averageConsumption: VehicleReports(logs: yearLogs, now: now, calendar: calendar).averageConsumption
            )
        }
        for index in summaries.indices.dropFirst() {
            let previous = summaries[index - 1]
            if previous.year == summaries[index].year - 1, previous.spend > 0 {
                summaries[index].spendChange = summaries[index].spend / previous.spend - 1
            }
        }
        return summaries.reversed()
    }
}
