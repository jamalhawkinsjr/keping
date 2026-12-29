import SwiftData
import SwiftUI

struct WalletDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let wallet: Wallet

    @State private var showingEditSheet = false
    @State private var showingReconcileSheet = false
    @State private var showingPayBillSheet = false
    @State private var showingDeleteConfirm = false
    @State private var actualBalanceInput: Double = 0
    @State private var reconcileNote: String = "Penyesuaian saldo"

    private var relatedTransactions: [Transaction] {
        let combined = wallet.outgoingTransactions + wallet.incomingTransactions
        var seen: Set<UUID> = []
        return combined
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(wallet.type.rawValue, systemImage: wallet.iconName)
                            .font(.subheadline)
                            .foregroundStyle(Color(hex: wallet.colorHex))
                        Spacer()
                        if wallet.excludeFromNetWorth {
                            Text("Dikecualikan dari Net Worth")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if wallet.isCreditCard {
                        Text(CurrencyFormatter.format(wallet.creditUsed))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(wallet.creditUsed > 0 ? KepingTheme.expense : .primary)

                        if let limit = wallet.creditLimit, limit > 0 {
                            ProgressView(value: min(wallet.creditUtilization, 1.0))
                                .tint(wallet.creditUtilization >= 0.85 ? KepingTheme.expense : KepingTheme.accent)
                            HStack {
                                Text("Limit: \(CurrencyFormatter.format(limit))")
                                Spacer()
                                Text("Sisa: \(CurrencyFormatter.format(wallet.creditRemaining))")
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                    } else {
                        Text(CurrencyFormatter.format(wallet.currentBalance))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .monospacedDigit()
                    }
                }
                .padding(.vertical, 4)
            }

            if wallet.isCreditCard {
                Section("Siklus Kartu Kredit") {
                    if let statementDay = wallet.statementDay {
                        LabeledContent("Tanggal Cetak Tagihan", value: "Setiap tgl \(statementDay)")
                    }
                    if let dueDay = wallet.dueDay {
                        LabeledContent("Tanggal Jatuh Tempo", value: "Setiap tgl \(dueDay)")
                    }
                    if let daysLeft = CreditCardService.daysUntilDue(for: wallet) {
                        LabeledContent(
                            "Jatuh Tempo Berikutnya",
                            value: daysLeft == 0 ? "Hari ini" : "\(daysLeft) hari lagi"
                        )
                    }

                    Button {
                        showingPayBillSheet = true
                    } label: {
                        Label("Bayar Tagihan", systemImage: "arrow.left.arrow.right")
                            .font(.body.weight(.semibold))
                    }
                    .disabled(wallet.creditUsed <= 0)
                }
            }

            Section("Aksi Saldo") {
                Button {
                    actualBalanceInput = wallet.isCreditCard ? wallet.creditUsed : wallet.currentBalance
                    showingReconcileSheet = true
                } label: {
                    Label("Rekonsiliasi Saldo", systemImage: "slider.horizontal.3")
                }
            }

            Section("Riwayat Transaksi (\(relatedTransactions.count))") {
                if relatedTransactions.isEmpty {
                    Text("Belum ada transaksi pada dompet ini.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(relatedTransactions) { tx in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.note.isEmpty ? (tx.category?.name ?? tx.type.rawValue) : tx.note)
                                    .font(.body)
                                    .lineLimit(1)
                                Text(tx.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(formattedDelta(for: tx))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(colorForTransaction(tx))
                        }
                    }
                }
            }

            Section {
                Button("Hapus Dompet", role: .destructive) {
                    showingDeleteConfirm = true
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(wallet.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Ubah") {
                    showingEditSheet = true
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            WalletFormView(walletToEdit: wallet)
        }
        .sheet(isPresented: $showingPayBillSheet) {
            PayCreditCardSheet(creditCard: wallet)
        }
        .sheet(isPresented: $showingReconcileSheet) {
            NavigationStack {
                Form {
                    Section {
                        LabeledContent(
                            wallet.isCreditCard ? "Pemakaian Tercatat" : "Saldo Tercatat",
                            value: CurrencyFormatter.format(wallet.isCreditCard ? wallet.creditUsed : wallet.currentBalance)
                        )
                        CurrencyTextField(
                            title: wallet.isCreditCard ? "Pemakaian Aktual" : "Saldo Aktual",
                            amount: $actualBalanceInput
                        )
                    } header: {
                        Text("Sesuaikan dengan Rekening Asli")
                    } footer: {
                        Text("Selisih akan dicatat otomatis sebagai transaksi penyesuaian tanpa mengubah riwayat sebelumnya.")
                    }

                    Section("Catatan") {
                        TextField("Catatan penyesuaian", text: $reconcileNote)
                    }
                }
                .navigationTitle("Rekonsiliasi Saldo")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Batal") { showingReconcileSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Simpan") {
                            applyReconciliation()
                            showingReconcileSheet = false
                        }
                    }
                }
            }
        }
        .confirmationDialog("Hapus dompet ini?", isPresented: $showingDeleteConfirm, titleVisibility: .visible) {
            Button("Hapus Dompet", role: .destructive) {
                LocalNotificationService.shared.cancelCreditCardReminders(for: wallet.id)
                modelContext.delete(wallet)
                try? modelContext.save()
                HapticManager.notify(.warning)
                dismiss()
            }
            Button("Batal", role: .cancel) {}
        } message: {
            Text("Riwayat transaksi tetap tersimpan, namun tautan dompet pada transaksi lama akan dikosongkan.")
        }
    }

    private func applyReconciliation() {
        let targetBalance = wallet.isCreditCard ? -abs(actualBalanceInput) : actualBalanceInput
        let diff = targetBalance - wallet.currentBalance
        guard abs(diff) >= 1 else { return }

        let adjustment = Transaction(
            amount: abs(diff),
            type: diff > 0 ? .income : .expense,
            date: .now,
            note: reconcileNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Penyesuaian saldo"
                : reconcileNote,
            isAdjustment: true,
            wallet: wallet
        )
        modelContext.insert(adjustment)
        try? modelContext.save()
        HapticManager.notify(.success)
    }

    private func formattedDelta(for tx: Transaction) -> String {
        switch tx.type {
        case .income:
            return CurrencyFormatter.format(tx.amount, showSign: true)
        case .expense:
            return CurrencyFormatter.format(-tx.amount)
        case .transfer:
            if tx.destinationWallet?.id == wallet.id {
                return CurrencyFormatter.format(tx.amount, showSign: true)
            }
            return CurrencyFormatter.format(-tx.amount)
        }
    }

    private func colorForTransaction(_ tx: Transaction) -> Color {
        switch tx.type {
        case .income:
            return KepingTheme.income
        case .expense:
            return KepingTheme.expense
        case .transfer:
            return tx.destinationWallet?.id == wallet.id ? KepingTheme.income : KepingTheme.transfer
        }
    }
}
