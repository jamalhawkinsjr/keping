import Foundation
import SwiftData

enum CreditCardService {
    static func nextOccurrence(ofDay day: Int, from reference: Date = .now, calendar: Calendar = .current) -> Date? {
        let clampedDay = min(max(day, 1), 28)
        let todayStart = calendar.startOfDay(for: reference)
        var components = calendar.dateComponents([.year, .month], from: todayStart)
        components.day = clampedDay

        guard let candidateThisMonth = calendar.date(from: components) else { return nil }
        if candidateThisMonth >= todayStart {
            return candidateThisMonth
        }
        return calendar.date(byAdding: .month, value: 1, to: candidateThisMonth)
    }

    static func daysUntilDue(for wallet: Wallet, from reference: Date = .now, calendar: Calendar = .current) -> Int? {
        guard wallet.isCreditCard, let dueDay = wallet.dueDay,
              let nextDue = nextOccurrence(ofDay: dueDay, from: reference, calendar: calendar) else {
            return nil
        }
        let todayStart = calendar.startOfDay(for: reference)
        return calendar.dateComponents([.day], from: todayStart, to: nextDue).day
    }

    @discardableResult
    static func payBill(
        creditCard: Wallet,
        from sourceWallet: Wallet,
        amount: Double,
        date: Date = .now,
        note: String = "",
        in context: ModelContext
    ) -> Transaction {
        let finalNote = note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Bayar tagihan \(creditCard.name)"
            : note
        let payment = Transaction(
            amount: amount,
            type: .transfer,
            date: date,
            note: finalNote,
            wallet: sourceWallet,
            destinationWallet: creditCard
        )
        context.insert(payment)
        try? context.save()
        return payment
    }
}
