import Foundation
import Observation

struct CategorySlice: Identifiable {
    let id: String
    let name: String
    let colorHex: String
    let amount: Double
    let percentage: Double
}

struct CashflowPoint: Identifiable {
    let id: String
    let label: String
    let date: Date
    let income: Double
    let expense: Double
}

struct BudgetStatus: Identifiable {
    let id: String
    let title: String
    let iconName: String
    let spent: Double
    let limit: Double
    let dailySafeSpend: Double

    var ratio: Double {
        guard limit > 0 else { return 0 }
        return spent / limit
    }

    var remaining: Double {
        limit - spent
    }
}

@Observable
final class AnalyticsViewModel {
    var selectedPeriod: ExportPeriod = .monthly
    var customStartDate: Date = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
    var customEndDate: Date = .now

    var activeRange: ClosedRange<Date> {
        selectedPeriod.dateRange(customStart: customStartDate, customEnd: customEndDate)
    }

    func analyticalTransactions(from all: [Transaction]) -> [Transaction] {
        let range = activeRange
        return all.filter { tx in
            !tx.isAdjustment && tx.type != .transfer && range.contains(tx.date)
        }
    }

    func summary(from all: [Transaction]) -> (income: Double, expense: Double, net: Double, savingsRate: Double) {
        let txs = analyticalTransactions(from: all)
        let income = txs.filter { $0.type == .income }.reduce(0.0) { $0 + $1.amount }
        let expense = txs.filter { $0.type == .expense }.reduce(0.0) { $0 + $1.amount }
        let net = income - expense
        let savingsRate = income > 0 ? (net / income) * 100.0 : 0.0
        return (income, expense, net, savingsRate)
    }

    func expenseSlices(from all: [Transaction]) -> [CategorySlice] {
        let expenses = analyticalTransactions(from: all).filter { $0.type == .expense }
        let totalExpense = expenses.reduce(0.0) { $0 + $1.amount }
        guard totalExpense > 0 else { return [] }

        let grouped = Dictionary(grouping: expenses) { tx in
            tx.category?.name ?? "Tanpa Kategori"
        }

        return grouped.map { name, txs in
            let sum = txs.reduce(0.0) { $0 + $1.amount }
            let colorHex = txs.first?.category?.colorHex ?? "#334155"
            return CategorySlice(
                id: name,
                name: name,
                colorHex: colorHex,
                amount: sum,
                percentage: (sum / totalExpense) * 100.0
            )
        }
        .sorted { $0.amount > $1.amount }
    }

    func cashflowSeries(from all: [Transaction]) -> [CashflowPoint] {
        let txs = analyticalTransactions(from: all)
        let calendar = Calendar.current
        let range = activeRange

        let daySpan = calendar.dateComponents([.day], from: range.lowerBound, to: range.upperBound).day ?? 0
        let granularity: Calendar.Component = (selectedPeriod == .yearly || daySpan > 62) ? .month : .day
        let labelFormatter = DateFormatter()
        labelFormatter.locale = Locale(identifier: "id_ID")
        if granularity == .month {
            let sameYear = calendar.isDate(range.lowerBound, equalTo: range.upperBound, toGranularity: .year)
            labelFormatter.dateFormat = sameYear ? "MMM" : "MMM yy"
        } else {
            labelFormatter.dateFormat = "d/M"
        }

        let grouped = Dictionary(grouping: txs) { tx -> Date in
            if granularity == .month {
                let comps = calendar.dateComponents([.year, .month], from: tx.date)
                return calendar.date(from: comps) ?? tx.date
            }
            return calendar.startOfDay(for: tx.date)
        }

        var points: [CashflowPoint] = []
        var cursor = granularity == .month
            ? (calendar.date(from: calendar.dateComponents([.year, .month], from: range.lowerBound)) ?? range.lowerBound)
            : calendar.startOfDay(for: range.lowerBound)

        let endCursor = range.upperBound
        var safetyCount = 0
        while cursor <= endCursor && safetyCount < 62 {
            let bucket = grouped[cursor] ?? []
            let income = bucket.filter { $0.type == .income }.reduce(0.0) { $0 + $1.amount }
            let expense = bucket.filter { $0.type == .expense }.reduce(0.0) { $0 + $1.amount }
            points.append(
                CashflowPoint(
                    id: "\(cursor.timeIntervalSince1970)",
                    label: labelFormatter.string(from: cursor),
                    date: cursor,
                    income: income,
                    expense: expense
                )
            )
            cursor = calendar.date(byAdding: granularity, value: 1, to: cursor) ?? endCursor.addingTimeInterval(1)
            safetyCount += 1
        }

        return points
    }

    func monthlyBudgets(categories: [Category], transactions: [Transaction], reference: Date = .now) -> (total: BudgetStatus?, items: [BudgetStatus]) {
        let calendar = Calendar.current
        let daysInMonth = calendar.range(of: .day, in: .month, for: reference)?.count ?? 30
        let currentDay = calendar.component(.day, from: reference)
        let remainingDays = max(1, daysInMonth - currentDay + 1)

        let monthExpenses = transactions.filter { tx in
            !tx.isAdjustment &&
            tx.type == .expense &&
            calendar.isDate(tx.date, equalTo: reference, toGranularity: .month)
        }

        let budgetedCategories = categories
            .filter { $0.kind == .expense && ($0.monthlyBudget ?? 0) > 0 }
            .sorted { $0.name < $1.name }

        let items: [BudgetStatus] = budgetedCategories.map { cat in
            let limit = cat.monthlyBudget ?? 0
            let spent = monthExpenses
                .filter { $0.category?.id == cat.id }
                .reduce(0.0) { $0 + $1.amount }
            let remaining = max(0, limit - spent)
            return BudgetStatus(
                id: cat.id.uuidString,
                title: cat.name,
                iconName: cat.iconName,
                spent: spent,
                limit: limit,
                dailySafeSpend: remaining / Double(remainingDays)
            )
        }

        let totalLimit = items.reduce(0.0) { $0 + $1.limit }
        let totalStatus: BudgetStatus?
        if totalLimit > 0 {
            let totalSpent = items.reduce(0.0) { $0 + $1.spent }
            let totalRemaining = max(0, totalLimit - totalSpent)
            totalStatus = BudgetStatus(
                id: "total-monthly-budget",
                title: "Total Anggaran Bulan Ini",
                iconName: "chart.bar.fill",
                spent: totalSpent,
                limit: totalLimit,
                dailySafeSpend: totalRemaining / Double(remainingDays)
            )
        } else {
            totalStatus = nil
        }

        return (totalStatus, items)
    }
}
