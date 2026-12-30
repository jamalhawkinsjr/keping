import Foundation
import SwiftData

enum WalletType: String, Codable, CaseIterable, Identifiable {
    case cash = "Tunai"
    case bank = "Rekening Bank"
    case eWallet = "E-Wallet"
    case savings = "Tabungan"
    case investment = "Investasi"
    case creditCard = "Kartu Kredit"

    var id: String { rawValue }

    var defaultIcon: String {
        switch self {
        case .cash: return "banknote"
        case .bank: return "building.columns"
        case .eWallet: return "iphone.radiowaves.left.and.right"
        case .savings: return "tray.full"
        case .investment: return "chart.line.uptrend.xyaxis"
        case .creditCard: return "creditcard"
        }
    }
}

@Model
final class Wallet {
    var id: UUID
    var name: String
    var typeRaw: String
    var iconName: String
    var colorHex: String
    var initialBalance: Double
    var excludeFromNetWorth: Bool
    var creditLimit: Double?
    var statementDay: Int?
    var dueDay: Int?
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Transaction.wallet)
    var outgoingTransactions: [Transaction]

    @Relationship(deleteRule: .nullify, inverse: \Transaction.destinationWallet)
    var incomingTransactions: [Transaction]

    @Relationship(deleteRule: .nullify, inverse: \RecurringTransaction.wallet)
    var recurringOutgoing: [RecurringTransaction]

    @Relationship(deleteRule: .nullify, inverse: \RecurringTransaction.destinationWallet)
    var recurringIncoming: [RecurringTransaction]

    @Relationship(deleteRule: .nullify, inverse: \SplitReceivable.sourceWallet)
    var splitReceivablesPaid: [SplitReceivable]

    @Relationship(deleteRule: .nullify, inverse: \SplitReceivable.settledWallet)
    var splitReceivablesSettled: [SplitReceivable]

    @Relationship(deleteRule: .cascade, inverse: \WalletValueSnapshot.wallet)
    var valueSnapshots: [WalletValueSnapshot]

    var type: WalletType {
        get { WalletType(rawValue: typeRaw) ?? .cash }
        set { typeRaw = newValue.rawValue }
    }

    var isCreditCard: Bool {
        type == .creditCard
    }

    var isInvestment: Bool {
        type == .investment
    }

    var currentBalance: Double {
        let outgoingDelta = outgoingTransactions.reduce(0.0) { partial, tx in
            switch tx.type {
            case .income:
                return partial + tx.amount
            case .expense:
                return partial - tx.amount
            case .transfer:
                return partial - (tx.amount + tx.adminFee)
            }
        }
        let incomingDelta = incomingTransactions.reduce(0.0) { partial, tx in
            tx.type == .transfer ? partial + tx.amount : partial
        }
        return initialBalance + outgoingDelta + incomingDelta
    }

    var profitLossAmount: Double {
        currentBalance - initialBalance
    }

    var profitLossPercentage: Double {
        guard initialBalance > 0 else { return 0 }
        return ((currentBalance - initialBalance) / initialBalance) * 100.0
    }

    var creditUsed: Double {
        guard isCreditCard else { return 0 }
        return max(0, -currentBalance)
    }

    var creditRemaining: Double {
        guard isCreditCard, let limit = creditLimit else { return 0 }
        return max(0, limit - creditUsed)
    }

    var creditUtilization: Double {
        guard isCreditCard, let limit = creditLimit, limit > 0 else { return 0 }
        return creditUsed / limit
    }

    init(
        id: UUID = UUID(),
        name: String,
        type: WalletType,
        iconName: String? = nil,
        colorHex: String = "#0F766E",
        initialBalance: Double = 0,
        excludeFromNetWorth: Bool = false,
        creditLimit: Double? = nil,
        statementDay: Int? = nil,
        dueDay: Int? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.iconName = iconName ?? type.defaultIcon
        self.colorHex = colorHex
        self.initialBalance = initialBalance
        self.excludeFromNetWorth = excludeFromNetWorth
        self.creditLimit = creditLimit
        self.statementDay = statementDay
        self.dueDay = dueDay
        self.createdAt = createdAt
        self.outgoingTransactions = []
        self.incomingTransactions = []
        self.recurringOutgoing = []
        self.recurringIncoming = []
        self.splitReceivablesPaid = []
        self.splitReceivablesSettled = []
        self.valueSnapshots = []
    }
}
