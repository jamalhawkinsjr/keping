import SwiftData
import SwiftUI

struct DashboardView: View {
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \SplitReceivable.date, order: .reverse) private var receivables: [SplitReceivable]

    let navigation: AppNavigationViewModel
    @State private var viewModel = DashboardViewModel()
    @State private var showingAddWallet = false

    private func t(_ id: String, _ en: String) -> String {
        L10n.t(id, en, languageRaw: languageRaw)
    }

    private var netWorth: Double {
        viewModel.totalNetWorth(wallets: wallets)
    }

    private var monthly: (income: Double, expense: Double, net: Double) {
        viewModel.monthlySummary(transactions: transactions)
    }

    private var regularWallets: [Wallet] {
        viewModel.regularWallets(from: wallets)
    }

    private var investmentWallets: [Wallet] {
        viewModel.investmentWallets(from: wallets)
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
                            Text(t("Total Kekayaan Bersih", "Total Net Worth"))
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
                                Label(t("Pemasukan", "Income"), systemImage: "arrow.down.left")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(CurrencyFormatter.format(monthly.income))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(KepingTheme.income)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .leading, spacing: 3) {
                                Label(t("Pengeluaran", "Expense"), systemImage: "arrow.up.right")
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
                    Text(t("Ringkasan Bulan Ini", "This Month Summary"))
                }

                if !activeReceivables.isEmpty {
                    Section(t("Talangan & Piutang", "Split Bill & Advances")) {
                        NavigationLink {
                            ReceivablesListView()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.2")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(KepingTheme.accent)
                                    .frame(width: 28, height: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t("Belum Lunas", "Unsettled"))
                                        .font(.body.weight(.medium))
                                    Text(t(
                                        "\(activeReceivables.count) orang belum melunasi",
                                        "\(activeReceivables.count) pending settlement(s)"
                                    ))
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
                            title: t("Belum Ada Dompet", "No Wallets Yet"),
                            message: t(
                                "Tambahkan dompet tunai, rekening bank, e-wallet, investasi, atau kartu kredit untuk mulai mencatat saldo.",
                                "Add a cash, bank, e-wallet, investment, or credit card account to start tracking your balance."
                            ),
                            systemImage: "wallet.pass",
                            actionTitle: t("Tambah Dompet", "Add Wallet")
                        ) {
                            showingAddWallet = true
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    if !regularWallets.isEmpty {
                        Section(t("Dompet & Rekening", "Wallets & Accounts")) {
                            ForEach(regularWallets) { wallet in
                                NavigationLink {
                                    WalletDetailView(wallet: wallet)
                                } label: {
                                    WalletRowView(wallet: wallet)
                                }
                            }
                        }
                    }

                    if !investmentWallets.isEmpty {
                        Section(t("Investasi", "Investments")) {
                            ForEach(investmentWallets) { wallet in
                                NavigationLink {
                                    WalletDetailView(wallet: wallet)
                                } label: {
                                    WalletRowView(wallet: wallet)
                                }
                            }
                        }
                    }

                    if !creditCards.isEmpty {
                        Section(t("Kartu Kredit", "Credit Cards")) {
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image("KepingLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)
                            .clipShape(RoundedRectangle(cornerRadius: 7))

                        Text("keping")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("keping")
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddWallet = true
                    } label: {
                        Label(t("Tambah Dompet", "Add Wallet"), systemImage: "plus.circle")
                    }
                }
            }
            .sheet(isPresented: $showingAddWallet) {
                WalletFormView()
            }
        }
    }
}
