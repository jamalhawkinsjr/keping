import SwiftData
import SwiftUI

struct RecurringListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RecurringTransaction.nextDueDate) private var rules: [RecurringTransaction]

    var body: some View {
        Group {
            if rules.isEmpty {
                EmptyStateView(
                    title: "Belum Ada Transaksi Berulang",
                    message: "Aktifkan opsi Transaksi Berulang saat menambahkan transaksi baru untuk jadwal rutin harian, mingguan, bulanan, atau tahunan.",
                    systemImage: "repeat"
                )
            } else {
                List {
                    ForEach(rules) { rule in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rule.title)
                                    .font(.body.weight(.medium))
                                Text("\(rule.frequency.rawValue) · Berikutnya \(rule.nextDueDate.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(CurrencyFormatter.format(rule.amount))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(rule.type == .income ? KepingTheme.income : KepingTheme.expense)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { rule.isActive },
                                set: { newValue in
                                    rule.isActive = newValue
                                    try? modelContext.save()
                                }
                            ))
                            .labelsHidden()
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            modelContext.delete(rules[index])
                        }
                        try? modelContext.save()
                        HapticManager.notify(.warning)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Transaksi Berulang")
        .navigationBarTitleDisplayMode(.inline)
    }
}
