import Foundation
import SwiftData

enum RecurrenceFrequency: String, Codable, CaseIterable, Identifiable {
    case daily = "Harian"
    case weekly = "Mingguan"
    case monthly = "Bulanan"
    case yearly = "Tahunan"

    var id: String { rawValue }

    func nextDate(after date: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .daily:
            return calendar.date(byAdding: .day, value: 1, to: date) ?? date
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: date) ?? date
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: date) ?? date
        case .yearly:
            return calendar.date(byAdding: .year, value: 1, to: date) ?? date
        }
    }
}

@Model
final class RecurringTransaction {
    var id: UUID
    var title: String
    var amount: Double
    var typeRaw: String
    var frequencyRaw: String
    var nextDueDate: Date
    var isActive: Bool
    var note: String
    var createdAt: Date

    var wallet: Wallet?
    var destinationWallet: Wallet?
    var category: Category?

    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }

    var frequency: RecurrenceFrequency {
        get { RecurrenceFrequency(rawValue: frequencyRaw) ?? .monthly }
        set { frequencyRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        title: String,
        amount: Double,
        type: TransactionType,
        frequency: RecurrenceFrequency,
        nextDueDate: Date,
        isActive: Bool = true,
        note: String = "",
        wallet: Wallet? = nil,
        destinationWallet: Wallet? = nil,
        category: Category? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.typeRaw = type.rawValue
        self.frequencyRaw = frequency.rawValue
        self.nextDueDate = nextDueDate
        self.isActive = isActive
        self.note = note
        self.wallet = wallet
        self.destinationWallet = destinationWallet
        self.category = category
        self.createdAt = createdAt
    }
}
