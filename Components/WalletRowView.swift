import SwiftUI

struct WalletRowView: View {
    let wallet: Wallet

    private var utilizationColor: Color {
        if wallet.creditUtilization >= 0.85 {
            return KepingTheme.expense
        } else if wallet.creditUtilization >= 0.6 {
            return KepingTheme.warning
        } else {
            return KepingTheme.accent
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: wallet.iconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(hex: wallet.colorHex))
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(wallet.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        if wallet.excludeFromNetWorth {
                            Text("Dikecualikan")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if wallet.isCreditCard, let dueDay = wallet.dueDay {
                        Text("Jatuh tempo tgl \(dueDay)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(wallet.type.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    if wallet.isCreditCard {
                        Text(CurrencyFormatter.format(wallet.creditUsed))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(wallet.creditUsed > 0 ? KepingTheme.expense : .primary)
                        if let limit = wallet.creditLimit, limit > 0 {
                            Text("dari \(CurrencyFormatter.compact(limit))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text(CurrencyFormatter.format(wallet.currentBalance))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(wallet.currentBalance < 0 ? KepingTheme.expense : .primary)
                    }
                }
            }

            if wallet.isCreditCard, let limit = wallet.creditLimit, limit > 0 {
                ProgressView(value: min(wallet.creditUtilization, 1.0))
                    .tint(utilizationColor)
            }
        }
        .padding(.vertical, 2)
    }
}
