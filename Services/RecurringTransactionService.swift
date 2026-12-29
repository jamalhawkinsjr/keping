import Foundation
import SwiftData

enum RecurringTransactionService {
    @discardableResult
    static func processDueTransactions(in context: ModelContext, now: Date = .now) -> Int {
        let descriptor = FetchDescriptor<RecurringTransaction>(
            predicate: #Predicate { $0.isActive == true }
        )

        guard let rules = try? context.fetch(descriptor) else { return 0 }
        var createdCount = 0

        for rule in rules {
            var guardIterations = 0
            while rule.nextDueDate <= now && guardIterations < 36 {
                let transaction = Transaction(
                    amount: rule.amount,
                    type: rule.type,
                    date: rule.nextDueDate,
                    note: rule.note.isEmpty ? rule.title : rule.note,
                    recurringRuleID: rule.id,
                    wallet: rule.wallet,
                    destinationWallet: rule.destinationWallet,
                    category: rule.category
                )
                context.insert(transaction)
                rule.nextDueDate = rule.frequency.nextDate(after: rule.nextDueDate)
                createdCount += 1
                guardIterations += 1
            }
        }

        if createdCount > 0 {
            try? context.save()
        }
        return createdCount
    }
}
