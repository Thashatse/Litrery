import Foundation
import Testing
@testable import LitreryiOS

struct VehicleReportsTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Africa/Johannesburg")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    private func log(_ date: Date, km: Double? = nil, litres: Double? = nil, cost: Double? = nil, l100: Double? = nil) -> FuelLog {
        FuelLog(date: date, kilometresDriven: km, litres: litres, costZar: cost, lPer100Km: l100)
    }

    @Test func averageConsumptionWeightsByDistance() {
        // 10 L over 100 km and 30 L over 500 km: 40 L / 600 km = 6.67, not the
        // 8.0 a plain average of 10 and 6 would give.
        let reports = VehicleReports(logs: [
            log(date(2026, 1, 1), km: 100, litres: 10),
            log(date(2026, 1, 8), km: 500, litres: 30),
            log(date(2026, 1, 9), litres: 99), // no km: left out
        ], calendar: calendar)
        #expect(abs(reports.averageConsumption! - 40.0 / 600 * 100) < 0.0001)
    }

    @Test func emptyHistoryHasNoAverages() {
        let reports = VehicleReports(logs: [], calendar: calendar)
        #expect(reports.averageConsumption == nil)
        #expect(reports.averageCost == nil)
        #expect(reports.averageDaysBetweenFills == nil)
        #expect(reports.consumptionPoints.isEmpty)
        #expect(reports.yearSummaries.isEmpty)
    }

    @Test func rollingAverageUsesLastFiveFillUps() {
        let values: [Double] = [5, 6, 7, 8, 9, 10]
        let logs = values.enumerated().map { log(date(2026, 1, $0.offset + 1), l100: $0.element) }
        let points = VehicleReports(logs: logs, calendar: calendar).consumptionPoints
        #expect(points.map(\.value) == values)
        #expect(points[0].rollingAverage == 5)
        #expect(points[1].rollingAverage == 5.5)
        #expect(points[5].rollingAverage == 8) // mean of 6…10
    }

    @Test func consumptionFallsBackToKmAndLitres() {
        let reports = VehicleReports(logs: [log(date(2026, 2, 1), km: 400, litres: 32)], calendar: calendar)
        #expect(reports.consumptionPoints.first?.value == 8)
    }

    @Test func bestAndWorstFillUps() {
        let reports = VehicleReports(logs: [
            log(date(2026, 1, 1), l100: 7.2), log(date(2026, 1, 2), l100: 6.1), log(date(2026, 1, 3), l100: 9.4),
        ], calendar: calendar)
        #expect(reports.bestConsumption?.value == 6.1)
        #expect(reports.worstConsumption?.value == 9.4)
    }

    @Test func monthlySpendCoversTwelveMonthsWithGaps() {
        let now = date(2026, 11, 20)
        let reports = VehicleReports(logs: [
            log(date(2026, 11, 2), km: 400, litres: 30, cost: 600),
            log(date(2026, 11, 15), km: 380, litres: 28, cost: 560),
            log(date(2026, 9, 10), cost: 500),
            log(date(2025, 11, 30), cost: 450),  // 12th month back: included
            log(date(2025, 10, 30), cost: 999),  // 13 months back: not
        ], now: now, calendar: calendar)
        let buckets = reports.monthlySpend
        #expect(buckets.count == 12)
        #expect(buckets.first?.month == calendar.date(from: DateComponents(year: 2025, month: 12, day: 1)))
        #expect(buckets.last?.spend == 1160)
        #expect(buckets.last?.litres == 58)
        #expect(buckets.last?.kilometres == 780)
        #expect(buckets.last?.fillUps == 2)
        #expect(buckets.filter { $0.spend == 0 }.count == 10)
        #expect(reports.spendThisMonth == 1160)
        #expect(reports.spendYearToDate == 1660)
        #expect(reports.spendLast12Months == 1660)
    }

    @Test func costPerKmAndPricePerLitre() {
        let points = VehicleReports(logs: [
            log(date(2026, 1, 1), km: 400, litres: 30, cost: 660),
            log(date(2026, 1, 2), litres: 20, cost: 440),     // no km: R/L only
            log(date(2026, 1, 3), km: 300, litres: 25),       // no cost: left out
        ], calendar: calendar).costPoints
        #expect(points.count == 2)
        #expect(points[0].randPerKm == 1.65)
        #expect(points[0].randPerLitre == 22)
        #expect(points[1].randPerKm == nil)
        #expect(points[1].randPerLitre == 22)
    }

    @Test func yearSummaryTotalsAndChange() {
        let years = VehicleReports(logs: [
            log(date(2024, 3, 1), km: 500, litres: 40, cost: 800),
            log(date(2025, 3, 1), km: 600, litres: 42, cost: 900),
            log(date(2025, 6, 1), km: 400, litres: 28, cost: 300),
            log(date(2026, 1, 1), cost: 600),
        ], calendar: calendar).yearSummaries
        #expect(years.map(\.year) == [2026, 2025, 2024])
        let y2025 = years[1]
        #expect(y2025.spend == 1200)
        #expect(y2025.kilometres == 1000)
        #expect(y2025.litres == 70)
        #expect(y2025.fillUps == 2)
        #expect(abs(y2025.averageConsumption! - 7) < 0.0001)
        #expect(abs(y2025.spendChange! - 0.5) < 0.0001)
        #expect(years[2].spendChange == nil)
        #expect(years[0].averageConsumption == nil)
    }
}
