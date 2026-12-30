import Foundation
import Observation

@Observable
final class DashboardViewModel {
    func totalNetWorth(wallets: [Wallet]) -> Double {
        wallets
            .filter { !$0.excludeFromNetWorth }
            .reduce(0.0) { $0 + $1.currentBalance }
    }

    func monthlySummary(transactions: [Transaction], reference: Date = .now) -> (income: Double, expense: Double, net: Double) {
        let calendar = Calendar.current
        let currentMonthTxs = transactions.filter { tx in
            !tx.isAdjustment &&
            tx.type != .transfer &&
            calendar.isDate(tx.date, equalTo: reference, toGranularity: .month)
        }

        let income = currentMonthTxs.filter { $0.type == .income }.reduce(0.0) { $0 + $1.amount }
        let expense = currentMonthTxs.filter { $0.type == .expense }.reduce(0.0) { $0 + $1.amount }
        return (income, expense, income - expense)
    }

    func regularWallets(from wallets: [Wallet]) -> [Wallet] {
        wallets.filter { !$0.isCreditCard && !$0.isInvestment }.sorted { $0.createdAt < $1.createdAt }
    }

    func investmentWallets(from wallets: [Wallet]) -> [Wallet] {
        wallets.filter(\.isInvestment).sorted { $0.createdAt < $1.createdAt }
    }

    func creditCards(from wallets: [Wallet]) -> [Wallet] {
        wallets.filter(\.isCreditCard).sorted { $0.createdAt < $1.createdAt }
    }
}
