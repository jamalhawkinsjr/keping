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
}
