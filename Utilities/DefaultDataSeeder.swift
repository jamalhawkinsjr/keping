import Foundation
import SwiftData

enum DefaultDataSeeder {
    static func seedIfNeeded(context: ModelContext) {
        let categoryDescriptor = FetchDescriptor<Category>()
        let existingCategories = (try? context.fetchCount(categoryDescriptor)) ?? 0

        if existingCategories == 0 {
            let defaults: [(String, String, String, CategoryKind)] = [
                ("Makan & Minum", "fork.knife", "#D97706", .expense),
                ("Transportasi", "car", "#2563EB", .expense),
                ("Belanja Harian", "bag", "#0F766E", .expense),
                ("Tagihan & Utilitas", "doc.text", "#DC2626", .expense),
                ("Kesehatan", "cross.case", "#BE123C", .expense),
                ("Hiburan", "film", "#4338CA", .expense),
                ("Pendidikan", "book", "#0369A1", .expense),
                ("Lainnya", "square.grid.2x2", "#334155", .expense),
                ("Gaji", "briefcase", "#15803D", .income),
                ("Bonus & Komisi", "banknote", "#0F766E", .income),
                ("Usaha & Freelance", "laptopcomputer", "#1D4ED8", .income),
                ("Pemasukan Lain", "plus.circle", "#334155", .income)
            ]

            for item in defaults {
                let category = Category(
                    name: item.0,
                    iconName: item.1,
                    colorHex: item.2,
                    kind: item.3,
                    isDefault: true
                )
                context.insert(category)
            }
            try? context.save()
        }
    }

    static func seedScreenshotDemoIfNeeded(context: ModelContext) {
        let existingWallets = (try? context.fetchCount(FetchDescriptor<Wallet>())) ?? 0
        guard existingWallets == 0 else { return }

        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        func cat(_ name: String) -> Category? {
            categories.first { $0.name == name }
        }

        cat("Makan & Minum")?.monthlyBudget = 2_500_000
        cat("Transportasi")?.monthlyBudget = 1_200_000
        cat("Belanja Harian")?.monthlyBudget = 1_800_000
        cat("Tagihan & Utilitas")?.monthlyBudget = 1_500_000

        let bca = Wallet(name: "BCA Utama", type: .bank, iconName: "building.columns", colorHex: "#1D4ED8", initialBalance: 12_500_000)
        let gopay = Wallet(name: "GoPay", type: .eWallet, iconName: "iphone.radiowaves.left.and.right", colorHex: "#0F766E", initialBalance: 1_250_000)
        let cash = Wallet(name: "Dompet Tunai", type: .cash, iconName: "banknote", colorHex: "#15803D", initialBalance: 650_000)
        let cc = Wallet(name: "Mandiri Visa", type: .creditCard, iconName: "creditcard", colorHex: "#BE123C", initialBalance: 0, creditLimit: 15_000_000, statementDay: 20, dueDay: 5)

        [bca, gopay, cash, cc].forEach { context.insert($0) }

        let cal = Calendar.current
        let now = Date.now
        func daysAgo(_ d: Int) -> Date {
            cal.date(byAdding: .day, value: -d, to: now) ?? now
        }

        let sampleTxs: [Transaction] = [
            Transaction(amount: 14_500_000, type: .income, date: daysAgo(12), note: "Gaji Bulanan", wallet: bca, category: cat("Gaji")),
            Transaction(amount: 2_400_000, type: .income, date: daysAgo(6), note: "Proyek UI Mobile", wallet: bca, category: cat("Usaha & Freelance")),
            Transaction(amount: 1_150_000, type: .expense, date: daysAgo(8), note: "Listrik & Internet Rumah", wallet: bca, category: cat("Tagihan & Utilitas")),
            Transaction(amount: 1_450_000, type: .expense, date: daysAgo(5), note: "Belanja Bulanan Supermarket", wallet: cc, category: cat("Belanja Harian")),
            Transaction(amount: 680_000, type: .expense, date: daysAgo(4), note: "Makan Malam Keluarga", wallet: cc, category: cat("Makan & Minum")),
            Transaction(amount: 420_000, type: .expense, date: daysAgo(3), note: "BBM & Tol Mingguan", wallet: gopay, category: cat("Transportasi")),
            Transaction(amount: 185_000, type: .expense, date: daysAgo(2), note: "Kopi & Makan Siang", wallet: gopay, category: cat("Makan & Minum")),
            Transaction(amount: 95_000, type: .expense, date: daysAgo(1), note: "Parkir & Sarapan", wallet: cash, category: cat("Makan & Minum")),
            Transaction(amount: 1_000_000, adminFee: 2_500, type: .transfer, date: daysAgo(2), note: "Top up GoPay", wallet: bca, destinationWallet: gopay)
        ]
        sampleTxs.forEach { context.insert($0) }

        let sampleReceivable = SplitReceivable(
            personName: "Dimas",
            amount: 145_000,
            note: "Makan Malam Tim",
            date: daysAgo(1),
            isSettled: false,
            sourceWallet: bca
        )
        context.insert(sampleReceivable)
        try? context.save()
    }
}
