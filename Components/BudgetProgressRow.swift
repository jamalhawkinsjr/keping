import SwiftUI

struct BudgetProgressRow: View {
    let status: BudgetStatus

    private var statusColor: Color {
        if status.ratio >= 1.0 {
            return KepingTheme.expense
        } else if status.ratio >= 0.75 {
            return KepingTheme.warning
        } else {
            return KepingTheme.income
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(status.title, systemImage: status.iconName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(Int((status.ratio * 100).rounded()))%")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(statusColor)
            }

            ProgressView(value: min(status.ratio, 1.0))
                .tint(statusColor)

            HStack {
                Text("\(CurrencyFormatter.format(status.spent)) / \(CurrencyFormatter.format(status.limit))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                if status.remaining >= 0 {
                    Text("Sisa \(CurrencyFormatter.format(status.remaining))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Text("Melebihi \(CurrencyFormatter.format(abs(status.remaining)))")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(KepingTheme.expense)
                }
            }

            if status.remaining > 0 {
                Text("Batas aman harian: \(CurrencyFormatter.format(status.dailySafeSpend))/hari")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
