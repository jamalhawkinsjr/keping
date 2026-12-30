import Foundation
import SwiftData

struct KepingBackupSnapshot: Codable {
    var version: Int
    var exportedAt: Date
    var wallets: [WalletDTO]
    var categories: [CategoryDTO]
    var transactions: [TransactionDTO]
    var recurringTransactions: [RecurringTransactionDTO]
    var splitReceivables: [SplitReceivableDTO]?
    var walletValueSnapshots: [WalletValueSnapshotDTO]?

    struct WalletDTO: Codable {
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
    }

    struct CategoryDTO: Codable {
        var id: UUID
        var name: String
        var iconName: String
        var colorHex: String
        var kindRaw: String
        var monthlyBudget: Double?
        var isDefault: Bool
        var createdAt: Date
    }

    struct TransactionDTO: Codable {
        var id: UUID
        var amount: Double
        var adminFee: Double?
        var typeRaw: String
        var date: Date
        var note: String
        var receiptFilename: String?
        var isAdjustment: Bool
        var recurringRuleID: UUID?
        var walletID: UUID?
        var destinationWalletID: UUID?
        var categoryID: UUID?
        var createdAt: Date
    }

    struct RecurringTransactionDTO: Codable {
        var id: UUID
        var title: String
        var amount: Double
        var typeRaw: String
        var frequencyRaw: String
        var nextDueDate: Date
        var isActive: Bool
        var note: String
        var walletID: UUID?
        var destinationWalletID: UUID?
        var categoryID: UUID?
        var createdAt: Date
    }

    struct SplitReceivableDTO: Codable {
        var id: UUID
        var personName: String
        var amount: Double
        var note: String
        var date: Date
        var isSettled: Bool
        var settledDate: Date?
        var sourceWalletID: UUID?
        var settledWalletID: UUID?
        var createdAt: Date
    }

    struct WalletValueSnapshotDTO: Codable {
        var id: UUID
        var date: Date
        var value: Double
        var note: String
        var walletID: UUID?
    }
}

enum BackupJSONError: LocalizedError {
    case unreadableFile
    case invalidFormat
    case unsupportedVersion

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "File backup tidak dapat dibaca."
        case .invalidFormat:
            return "File yang dipilih bukan file backup JSON Keping yang valid."
        case .unsupportedVersion:
            return "Versi file backup tidak didukung oleh Keping."
        }
    }
}

enum BackupJSONService {
    static func exportBackup(from context: ModelContext) throws -> URL {
        let wallets = try context.fetch(FetchDescriptor<Wallet>())
        let categories = try context.fetch(FetchDescriptor<Category>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let recurring = try context.fetch(FetchDescriptor<RecurringTransaction>())
        let receivables = try context.fetch(FetchDescriptor<SplitReceivable>())
        let snapshots = try context.fetch(FetchDescriptor<WalletValueSnapshot>())

        let snapshot = KepingBackupSnapshot(
            version: 1,
            exportedAt: .now,
            wallets: wallets.map {
                .init(
                    id: $0.id,
                    name: $0.name,
                    typeRaw: $0.typeRaw,
                    iconName: $0.iconName,
                    colorHex: $0.colorHex,
                    initialBalance: $0.initialBalance,
                    excludeFromNetWorth: $0.excludeFromNetWorth,
                    creditLimit: $0.creditLimit,
                    statementDay: $0.statementDay,
                    dueDay: $0.dueDay,
                    createdAt: $0.createdAt
                )
            },
            categories: categories.map {
                .init(
                    id: $0.id,
                    name: $0.name,
                    iconName: $0.iconName,
                    colorHex: $0.colorHex,
                    kindRaw: $0.kindRaw,
                    monthlyBudget: $0.monthlyBudget,
                    isDefault: $0.isDefault,
                    createdAt: $0.createdAt
                )
            },
            transactions: transactions.map {
                .init(
                    id: $0.id,
                    amount: $0.amount,
                    adminFee: $0.adminFee,
                    typeRaw: $0.typeRaw,
                    date: $0.date,
                    note: $0.note,
                    receiptFilename: $0.receiptFilename,
                    isAdjustment: $0.isAdjustment,
                    recurringRuleID: $0.recurringRuleID,
                    walletID: $0.wallet?.id,
                    destinationWalletID: $0.destinationWallet?.id,
                    categoryID: $0.category?.id,
                    createdAt: $0.createdAt
                )
            },
            recurringTransactions: recurring.map {
                .init(
                    id: $0.id,
                    title: $0.title,
                    amount: $0.amount,
                    typeRaw: $0.typeRaw,
                    frequencyRaw: $0.frequencyRaw,
                    nextDueDate: $0.nextDueDate,
                    isActive: $0.isActive,
                    note: $0.note,
                    walletID: $0.wallet?.id,
                    destinationWalletID: $0.destinationWallet?.id,
                    categoryID: $0.category?.id,
                    createdAt: $0.createdAt
                )
            },
            splitReceivables: receivables.map {
                .init(
                    id: $0.id,
                    personName: $0.personName,
                    amount: $0.amount,
                    note: $0.note,
                    date: $0.date,
                    isSettled: $0.isSettled,
                    settledDate: $0.settledDate,
                    sourceWalletID: $0.sourceWallet?.id,
                    settledWalletID: $0.settledWallet?.id,
                    createdAt: $0.createdAt
                )
            },
            walletValueSnapshots: snapshots.map {
                .init(
                    id: $0.id,
                    date: $0.date,
                    value: $0.value,
                    note: $0.note,
                    walletID: $0.wallet?.id
                )
            }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        let filename = "Keping_Backup_\(formatter.string(from: .now)).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func restoreBackup(from url: URL, into context: ModelContext) throws -> (wallets: Int, transactions: Int) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        guard let data = try? Data(contentsOf: url) else {
            throw BackupJSONError.unreadableFile
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot: KepingBackupSnapshot
        do {
            snapshot = try decoder.decode(KepingBackupSnapshot.self, from: data)
        } catch {
            throw BackupJSONError.invalidFormat
        }

        guard snapshot.version == 1 else {
            throw BackupJSONError.unsupportedVersion
        }

        try context.delete(model: WalletValueSnapshot.self)
        try context.delete(model: SplitReceivable.self)
        try context.delete(model: Transaction.self)
        try context.delete(model: RecurringTransaction.self)
        try context.delete(model: Wallet.self)
        try context.delete(model: Category.self)

        var walletMap: [UUID: Wallet] = [:]
        for dto in snapshot.wallets {
            let wallet = Wallet(
                id: dto.id,
                name: dto.name,
                type: WalletType(rawValue: dto.typeRaw) ?? .cash,
                iconName: dto.iconName,
                colorHex: dto.colorHex,
                initialBalance: dto.initialBalance,
                excludeFromNetWorth: dto.excludeFromNetWorth,
                creditLimit: dto.creditLimit,
                statementDay: dto.statementDay,
                dueDay: dto.dueDay,
                createdAt: dto.createdAt
            )
            context.insert(wallet)
            walletMap[dto.id] = wallet
        }

        var categoryMap: [UUID: Category] = [:]
        for dto in snapshot.categories {
            let category = Category(
                id: dto.id,
                name: dto.name,
                iconName: dto.iconName,
                colorHex: dto.colorHex,
                kind: CategoryKind(rawValue: dto.kindRaw) ?? .expense,
                monthlyBudget: dto.monthlyBudget,
                isDefault: dto.isDefault,
                createdAt: dto.createdAt
            )
            context.insert(category)
            categoryMap[dto.id] = category
        }

        for dto in snapshot.transactions {
            let tx = Transaction(
                id: dto.id,
                amount: dto.amount,
                adminFee: dto.adminFee ?? 0,
                type: TransactionType(rawValue: dto.typeRaw) ?? .expense,
                date: dto.date,
                note: dto.note,
                receiptFilename: dto.receiptFilename,
                isAdjustment: dto.isAdjustment,
                recurringRuleID: dto.recurringRuleID,
                wallet: dto.walletID.flatMap { walletMap[$0] },
                destinationWallet: dto.destinationWalletID.flatMap { walletMap[$0] },
                category: dto.categoryID.flatMap { categoryMap[$0] },
                createdAt: dto.createdAt
            )
            context.insert(tx)
        }

        for dto in snapshot.recurringTransactions {
            let rec = RecurringTransaction(
                id: dto.id,
                title: dto.title,
                amount: dto.amount,
                type: TransactionType(rawValue: dto.typeRaw) ?? .expense,
                frequency: RecurrenceFrequency(rawValue: dto.frequencyRaw) ?? .monthly,
                nextDueDate: dto.nextDueDate,
                isActive: dto.isActive,
                note: dto.note,
                wallet: dto.walletID.flatMap { walletMap[$0] },
                destinationWallet: dto.destinationWalletID.flatMap { walletMap[$0] },
                category: dto.categoryID.flatMap { categoryMap[$0] },
                createdAt: dto.createdAt
            )
            context.insert(rec)
        }

        for dto in snapshot.splitReceivables ?? [] {
            let rec = SplitReceivable(
                id: dto.id,
                personName: dto.personName,
                amount: dto.amount,
                note: dto.note,
                date: dto.date,
                isSettled: dto.isSettled,
                settledDate: dto.settledDate,
                sourceWallet: dto.sourceWalletID.flatMap { walletMap[$0] },
                settledWallet: dto.settledWalletID.flatMap { walletMap[$0] },
                createdAt: dto.createdAt
            )
            context.insert(rec)
        }

        for dto in snapshot.walletValueSnapshots ?? [] {
            let snap = WalletValueSnapshot(
                id: dto.id,
                date: dto.date,
                value: dto.value,
                note: dto.note,
                wallet: dto.walletID.flatMap { walletMap[$0] }
            )
            context.insert(snap)
        }

        try context.save()
        return (snapshot.wallets.count, snapshot.transactions.count)
    }
}
