import Foundation
import SwiftData

@Model
final class SplitReceivable {
    var id: UUID
    var personName: String
    var amount: Double
    var note: String
    var date: Date
    var isSettled: Bool
    var settledDate: Date?
    var createdAt: Date

    var sourceWallet: Wallet?
    var settledWallet: Wallet?

    init(
        id: UUID = UUID(),
        personName: String,
        amount: Double,
        note: String = "",
        date: Date = .now,
        isSettled: Bool = false,
        settledDate: Date? = nil,
        sourceWallet: Wallet? = nil,
        settledWallet: Wallet? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.personName = personName
        self.amount = amount
        self.note = note
        self.date = date
        self.isSettled = isSettled
        self.settledDate = settledDate
        self.sourceWallet = sourceWallet
        self.settledWallet = settledWallet
        self.createdAt = createdAt
    }
}
