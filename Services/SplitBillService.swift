import Foundation
import SwiftData

struct SplitParticipant: Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var isSelf: Bool
}

struct SplitLineItem: Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var amount: Double
    var assignedParticipantIDs: Set<UUID>
}

struct SplitShareResult: Identifiable, Equatable {
    let participant: SplitParticipant
    let subtotal: Double
    let extraShare: Double
    var total: Double { max(0, subtotal + extraShare) }
    var id: UUID { participant.id }
}

enum SplitBillService {
    static func calculateShares(
        items: [SplitLineItem],
        participants: [SplitParticipant],
        tax: Double,
        serviceCharge: Double,
        discount: Double = 0
    ) -> [SplitShareResult] {
        var subtotals: [UUID: Double] = [:]
        for p in participants {
            subtotals[p.id] = 0
        }

        for item in items where item.amount > 0 {
            let assignees = participants.filter { item.assignedParticipantIDs.contains($0.id) }
            let targets = assignees.isEmpty ? participants : assignees
            guard !targets.isEmpty else { continue }
            let splitAmount = item.amount / Double(targets.count)
            for target in targets {
                subtotals[target.id, default: 0] += splitAmount
            }
        }

        let totalSubtotal = subtotals.values.reduce(0, +)
        let netExtra = max(0, tax) + max(0, serviceCharge) - max(0, discount)

        return participants.map { participant in
            let sub = subtotals[participant.id] ?? 0
            let extra: Double
            if totalSubtotal > 0 {
                extra = netExtra * (sub / totalSubtotal)
            } else if !participants.isEmpty {
                extra = netExtra / Double(participants.count)
            } else {
                extra = 0
            }
            return SplitShareResult(
                participant: participant,
                subtotal: sub.rounded(),
                extraShare: extra.rounded()
            )
        }
    }

    static func recordSplitBill(
        title: String,
        date: Date,
        wallet: Wallet,
        category: Category?,
        receiptFilename: String?,
        shares: [SplitShareResult],
        in context: ModelContext
    ) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Split Bill"
            : title.trimmingCharacters(in: .whitespacesAndNewlines)

        let selfShare = shares.first(where: { $0.participant.isSelf })?.total ?? 0
        if selfShare > 0 {
            let myExpense = Transaction(
                amount: selfShare,
                type: .expense,
                date: date,
                note: "\(cleanTitle) (Porsi Saya)",
                receiptFilename: receiptFilename,
                isAdjustment: false,
                wallet: wallet,
                category: category
            )
            context.insert(myExpense)
        }

        let friendShares = shares.filter { !$0.participant.isSelf && $0.total > 0 }
        let totalAdvanced = friendShares.reduce(0.0) { $0 + $1.total }

        if totalAdvanced > 0 {
            let names = friendShares.map(\.participant.name).joined(separator: ", ")
            let advanceOutflow = Transaction(
                amount: totalAdvanced,
                type: .expense,
                date: date,
                note: "Talangan \(cleanTitle): \(names)",
                receiptFilename: nil,
                isAdjustment: true,
                wallet: wallet,
                category: nil
            )
            context.insert(advanceOutflow)

            for share in friendShares {
                let receivable = SplitReceivable(
                    personName: share.participant.name,
                    amount: share.total,
                    note: cleanTitle,
                    date: date,
                    isSettled: false,
                    sourceWallet: wallet
                )
                context.insert(receivable)
            }
        }

        try? context.save()
    }

    static func settle(
        receivable: SplitReceivable,
        into wallet: Wallet,
        in context: ModelContext
    ) {
        guard !receivable.isSettled else { return }
        receivable.isSettled = true
        receivable.settledDate = .now
        receivable.settledWallet = wallet

        let reimbursement = Transaction(
            amount: receivable.amount,
            type: .income,
            date: .now,
            note: "Pelunasan Talangan: \(receivable.personName) (\(receivable.note))",
            isAdjustment: true,
            wallet: wallet
        )
        context.insert(reimbursement)
        try? context.save()
    }
}
