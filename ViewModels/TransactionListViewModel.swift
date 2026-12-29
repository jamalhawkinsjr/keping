import Foundation
import Observation

struct TransactionDayGroup: Identifiable {
    let date: Date
    let transactions: [Transaction]

    var id: Date { date }

    var netAmount: Double {
        transactions.reduce(0.0) { partial, tx in
            switch tx.type {
            case .income: return partial + tx.amount
            case .expense: return partial - tx.amount
            case .transfer: return partial
            }
        }
    }
}

@Observable
final class TransactionListViewModel {
    var searchText: String = ""
    var selectedType: TransactionType?
    var selectedWalletID: UUID?
    var selectedCategoryID: UUID?
    var useDateFilter: Bool = false
    var startDate: Date = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
    var endDate: Date = .now

    var hasActiveFilters: Bool {
        selectedType != nil || selectedWalletID != nil || selectedCategoryID != nil || useDateFilter
    }

    func resetFilters() {
        selectedType = nil
        selectedWalletID = nil
        selectedCategoryID = nil
        useDateFilter = false
    }

    func filteredTransactions(from all: [Transaction]) -> [Transaction] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let calendar = Calendar.current
        let rangeStart = calendar.startOfDay(for: min(startDate, endDate))
        let rangeEnd = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: max(startDate, endDate)) ?? max(startDate, endDate)

        return all.filter { tx in
            if let type = selectedType, tx.type != type {
                return false
            }
            if let walletID = selectedWalletID,
               tx.wallet?.id != walletID && tx.destinationWallet?.id != walletID {
                return false
            }
            if let categoryID = selectedCategoryID, tx.category?.id != categoryID {
                return false
            }
            if useDateFilter && !(rangeStart...rangeEnd).contains(tx.date) {
                return false
            }
            if !query.isEmpty {
                let noteMatch = tx.note.lowercased().contains(query)
                let categoryMatch = (tx.category?.name ?? "").lowercased().contains(query)
                let walletMatch = (tx.wallet?.name ?? "").lowercased().contains(query)
                let amountFormatted = CurrencyFormatter.formatDigitsOnly(tx.amount).lowercased()
                let amountPlain = String(Int(tx.amount.rounded()))
                let amountMatch = amountFormatted.contains(query) || amountPlain.contains(query)
                return noteMatch || categoryMatch || walletMatch || amountMatch
            }
            return true
        }
        .sorted { $0.date > $1.date }
    }

    func groupedByDay(from all: [Transaction]) -> [TransactionDayGroup] {
        let filtered = filteredTransactions(from: all)
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filtered) { tx in
            calendar.startOfDay(for: tx.date)
        }
        return grouped
            .map { TransactionDayGroup(date: $0.key, transactions: $0.value) }
            .sorted { $0.date > $1.date }
    }
}
