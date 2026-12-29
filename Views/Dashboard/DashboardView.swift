import SwiftData
import SwiftUI

struct DashboardView: View {
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    let navigation: AppNavigationViewModel
    @State private var viewModel = DashboardViewModel()
    @State private var showingAddWallet = false

    private var netWorth: Double {
        viewModel.totalNetWorth(wallets: wallets)
    }

    private var monthly: (income: Double, expense: Double, net: Double) {
        viewModel.monthlySummary(transactions: transactions)
    }

    private var regularWallets: [Wallet] {
        viewModel.regularWallets(from: wallets)
    }

    private var creditCards: [Wallet] {
        viewModel.creditCards(from: wallets)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Total Kekayaan Bersih")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(CurrencyFormatter.format(netWorth))
                                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(netWorth < 0 ? KepingTheme.expense : .primary)
                                .minimumScaleFactor(0.75)
                                .lineLimit(1)
                        }

                        Divider()

                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 3) {
                                Label("Pemasukan", systemImage: "arrow.down.left")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(CurrencyFormatter.format(monthly.income))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(KepingTheme.income)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .leading, spacing: 3) {
                                Label("Pengeluaran", systemImage: "arrow.up.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(CurrencyFormatter.format(monthly.expense))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(KepingTheme.expense)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.vertical, 6)
                } header: {
                    Text("Ringkasan Bulan Ini")
                }

                if wallets.isEmpty {
                    Section {
                        EmptyStateView(
                            title: "Belum Ada Dompet",
                            message: "Tambahkan dompet tunai, rekening bank, e-wallet, atau kartu kredit untuk mulai mencatat saldo.",
                            systemImage: "wallet.pass",
                            actionTitle: "Tambah Dompet"
                        ) {
                            showingAddWallet = true
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    if !regularWallets.isEmpty {
                        Section("Dompet & Rekening") {
                            ForEach(regularWallets) { wallet in
                                NavigationLink {
                                    WalletDetailView(wallet: wallet)
                                } label: {
                                    WalletRowView(wallet: wallet)
                                }
                            }
                        }
                    }

                    if !creditCards.isEmpty {
                        Section("Kartu Kredit") {
                            ForEach(creditCards) { card in
                                NavigationLink {
                                    WalletDetailView(wallet: card)
                                } label: {
                                    WalletRowView(wallet: card)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("keping")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddWallet = true
                    } label: {
                        Label("Tambah Dompet", systemImage: "plus.circle")
                    }
                }
            }
            .sheet(isPresented: $showingAddWallet) {
                WalletFormView()
            }
        }
    }
}
