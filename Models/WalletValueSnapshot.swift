import Foundation
import SwiftData

@Model
final class WalletValueSnapshot {
    var id: UUID
    var date: Date
    var value: Double
    var note: String

    var wallet: Wallet?

    init(
        id: UUID = UUID(),
        date: Date = .now,
        value: Double,
        note: String = "",
        wallet: Wallet? = nil
    ) {
        self.id = id
        self.date = date
        self.value = value
        self.note = note
        self.wallet = wallet
    }
}
