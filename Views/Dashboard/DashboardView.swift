import SwiftData
import SwiftUI

struct DashboardView: View {
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \SplitReceivable.date, order: .reverse) private var receivables: [SplitReceivable]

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

    private var activeReceivables: [SplitReceivable] {
        receivables.filter { !$0.isSettled }
    }

    private var totalReceivables: Double {
        activeReceivables.reduce(0.0) { $0 + $1.amount }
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

                if !activeReceivables.isEmpty {
                    Section("Talangan & Piutang") {
                        NavigationLink {
                            ReceivablesListView()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.2")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(KepingTheme.accent)
                                    .frame(width: 28, height: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Belum Lunas")
                                        .font(.body.weight(.medium))
                                    Text("\(activeReceivables.count) orang belum melunasi")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text(CurrencyFormatter.format(totalReceivables))
                                    .font(.body.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(KepingTheme.accent)
                            }
                            .padding(.vertical, 2)
                        }
                    }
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
            .contentMargins(.bottom, 88, for: .scrollContent)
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
