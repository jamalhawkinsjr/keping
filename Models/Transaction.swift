import Foundation
import SwiftData

enum TransactionType: String, Codable, CaseIterable, Identifiable {
    case expense = "Pengeluaran"
    case income = "Pemasukan"
    case transfer = "Transfer"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .expense: return "arrow.up.right"
        case .income: return "arrow.down.left"
        case .transfer: return "arrow.left.arrow.right"
        }
    }
}

@Model
final class Transaction {
    var id: UUID
    var amount: Double
    var adminFee: Double
    var typeRaw: String
    var date: Date
    var note: String
    var receiptFilename: String?
    var isAdjustment: Bool
    var recurringRuleID: UUID?
    var createdAt: Date

    var wallet: Wallet?
    var destinationWallet: Wallet?
    var category: Category?

    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        amount: Double,
        adminFee: Double = 0,
        type: TransactionType,
        date: Date = .now,
        note: String = "",
        receiptFilename: String? = nil,
        isAdjustment: Bool = false,
        recurringRuleID: UUID? = nil,
        wallet: Wallet? = nil,
        destinationWallet: Wallet? = nil,
        category: Category? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.adminFee = adminFee
        self.typeRaw = type.rawValue
        self.date = date
        self.note = note
        self.receiptFilename = receiptFilename
        self.isAdjustment = isAdjustment
        self.recurringRuleID = recurringRuleID
        self.wallet = wallet
        self.destinationWallet = destinationWallet
        self.category = category
        self.createdAt = createdAt
    }
}
