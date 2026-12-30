import SwiftData
import SwiftUI

struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Category.name) private var categories: [Category]

    let navigation: AppNavigationViewModel

    @State private var viewModel = TransactionListViewModel()
    @State private var showingFilterSheet = false
    @State private var editingTransaction: Transaction?
    @State private var duplicatingTransaction: Transaction?

    private func t(_ id: String, _ en: String) -> String {
        L10n.t(id, en, languageRaw: languageRaw)
    }

    private var activeLocale: Locale {
        (AppLanguagePreference(rawValue: languageRaw) ?? .indonesian).locale
    }

    private var dayGroups: [TransactionDayGroup] {
        viewModel.groupedByDay(from: transactions)
    }

    var body: some View {
        NavigationStack {
            Group {
                if transactions.isEmpty {
                    EmptyStateView(
                        title: t("Belum Ada Transaksi", "No Transactions Yet"),
                        message: t(
                            "Catat pemasukan, pengeluaran, atau transfer pertama Anda secara manual atau lewat scan struk.",
                            "Record your first income, expense, or transfer manually or by scanning a receipt."
                        ),
                        systemImage: "list.bullet.rectangle",
                        actionTitle: t("Tambah Transaksi", "Add Transaction")
                    ) {
                        navigation.openManualEntry()
                    }
                } else if dayGroups.isEmpty {
                    EmptyStateView(
                        title: t("Tidak Ada Hasil", "No Results"),
                        message: t(
                            "Tidak ditemukan transaksi yang cocok dengan pencarian atau filter aktif.",
                            "No transactions match your active search or filters."
                        ),
                        systemImage: "magnifyingglass",
                        actionTitle: t("Reset Filter", "Reset Filters")
                    ) {
                        viewModel.searchText = ""
                        viewModel.resetFilters()
                    }
                } else {
                    List {
                        ForEach(dayGroups) { group in
                            Section {
                                ForEach(group.transactions) { tx in
                                    Button {
                                        editingTransaction = tx
                                    } label: {
                                        transactionRow(tx)
                                    }
                                    .buttonStyle(.plain)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(t("Hapus", "Delete"), role: .destructive) {
                                            deleteTransaction(tx)
                                        }
                                    }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        Button {
                                            duplicatingTransaction = tx
                                            HapticManager.impact(.light)
                                        } label: {
                                            Label(t("Duplikasi", "Duplicate"), systemImage: "doc.on.doc")
                                        }
                                        .tint(KepingTheme.accent)
                                    }
                                }
                            } header: {
                                HStack {
                                    Text(group.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).year().locale(activeLocale)))
                                    Spacer()
                                    if group.netAmount != 0 {
                                        Text(CurrencyFormatter.format(group.netAmount, showSign: true))
                                            .font(.caption.weight(.medium).monospacedDigit())
                                            .foregroundStyle(group.netAmount > 0 ? KepingTheme.income : KepingTheme.expense)
                                    }
                                }
                                .textCase(nil)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .contentMargins(.bottom, 88, for: .scrollContent)
                }
            }
            .navigationTitle(t("Transaksi", "Transactions"))
            .searchable(text: $viewModel.searchText, prompt: t("Cari catatan, kategori, dompet, nominal", "Search notes, category, wallet, amount"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingFilterSheet = true
                    } label: {
                        Label(
                            t("Filter", "Filter"),
                            systemImage: viewModel.hasActiveFilters
                                ? "line.3.horizontal.decrease.circle.fill"
                                : "line.3.horizontal.decrease.circle"
                        )
                    }
                }
            }
            .sheet(isPresented: $showingFilterSheet) {
                TransactionFilterSheet(
                    viewModel: viewModel,
                    wallets: wallets,
                    categories: categories
                )
            }
            .sheet(item: $editingTransaction) { tx in
                TransactionFormView(transactionToEdit: tx)
            }
            .sheet(item: $duplicatingTransaction) { tx in
                TransactionFormView(duplicateFrom: tx)
            }
        }
    }

    private func transactionRow(_ tx: Transaction) -> some View {
        HStack(spacing: 12) {
            Image(systemName: iconFor(tx))
                .font(.body.weight(.semibold))
                .foregroundStyle(iconColorFor(tx))
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(primaryTitle(for: tx))
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if tx.receiptFilename != nil {
                        Image(systemName: "paperclip")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(subtitle(for: tx))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(formattedAmount(for: tx))
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(amountColor(for: tx))

                Text(tx.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func primaryTitle(for tx: Transaction) -> String {
        if !tx.note.isEmpty {
            return tx.note
        }
        if tx.type == .transfer {
            return "Transfer ke \(tx.destinationWallet?.name ?? "Dompet")"
        }
        return tx.category?.name ?? tx.type.rawValue
    }

    private func subtitle(for tx: Transaction) -> String {
        switch tx.type {
        case .transfer:
            let from = tx.wallet?.name ?? "-"
            let to = tx.destinationWallet?.name ?? "-"
            if tx.adminFee > 0 {
                return "\(from) ke \(to) · Admin \(CurrencyFormatter.format(tx.adminFee))"
            }
            return "\(from) ke \(to)"
        case .income, .expense:
            let cat = tx.isAdjustment ? "Penyesuaian Saldo" : (tx.category?.name ?? "Tanpa Kategori")
            let wallet = tx.wallet?.name ?? "Tanpa Dompet"
            return "\(cat) · \(wallet)"
        }
    }

    private func iconFor(_ tx: Transaction) -> String {
        if tx.type == .transfer { return "arrow.left.arrow.right" }
        if tx.isAdjustment { return "slider.horizontal.3" }
        return tx.category?.iconName ?? tx.type.symbolName
    }

    private func iconColorFor(_ tx: Transaction) -> Color {
        if tx.type == .transfer { return KepingTheme.transfer }
        if let hex = tx.category?.colorHex { return Color(hex: hex) }
        return tx.type == .income ? KepingTheme.income : KepingTheme.expense
    }

    private func formattedAmount(for tx: Transaction) -> String {
        switch tx.type {
        case .income: return CurrencyFormatter.format(tx.amount, showSign: true)
        case .expense: return CurrencyFormatter.format(-tx.amount)
        case .transfer: return CurrencyFormatter.format(tx.amount)
        }
    }

    private func amountColor(for tx: Transaction) -> Color {
        switch tx.type {
        case .income: return KepingTheme.income
        case .expense: return KepingTheme.expense
        case .transfer: return KepingTheme.transfer
        }
    }

    private func deleteTransaction(_ tx: Transaction) {
        if let filename = tx.receiptFilename {
            ReceiptImageStore.delete(filename: filename)
        }
        modelContext.delete(tx)
        try? modelContext.save()
        HapticManager.notify(.warning)
    }
}
