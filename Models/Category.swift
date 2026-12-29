import Foundation
import SwiftData

enum CategoryKind: String, Codable, CaseIterable, Identifiable {
    case expense = "Pengeluaran"
    case income = "Pemasukan"

    var id: String { rawValue }
}

@Model
final class Category {
    var id: UUID
    var name: String
    var iconName: String
    var colorHex: String
    var kindRaw: String
    var monthlyBudget: Double?
    var isDefault: Bool
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Transaction.category)
    var transactions: [Transaction]

    @Relationship(deleteRule: .nullify, inverse: \RecurringTransaction.category)
    var recurringTransactions: [RecurringTransaction]

    var kind: CategoryKind {
        get { CategoryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String,
        colorHex: String,
        kind: CategoryKind,
        monthlyBudget: Double? = nil,
        isDefault: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.kindRaw = kind.rawValue
        self.monthlyBudget = monthlyBudget
        self.isDefault = isDefault
        self.createdAt = createdAt
        self.transactions = []
        self.recurringTransactions = []
    }
}
