import Charts
import SwiftData
import SwiftUI

struct WalletDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let wallet: Wallet

    @State private var showingEditSheet = false
    @State private var showingEditBalanceSheet = false
    @State private var showingPayBillSheet = false
    @State private var showingDeleteConfirm = false
    @State private var actualBalanceInput: Double = 0
    @State private var editBalanceNote: String = "Edit saldo"

    private struct ValuePoint: Identifiable {
        let id: String
        let date: Date
        let value: Double
    }

    private var relatedTransactions: [Transaction] {
        let combined = wallet.outgoingTransactions + wallet.incomingTransactions
        var seen: Set<UUID> = []
        return combined
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.date > $1.date }
    }

    private var valueChartPoints: [ValuePoint] {
        var points: [ValuePoint] = [
            ValuePoint(id: "initial", date: wallet.createdAt, value: wallet.initialBalance)
        ]

        let sortedSnapshots = wallet.valueSnapshots.sorted { $0.date < $1.date }
        for snap in sortedSnapshots {
            points.append(ValuePoint(id: snap.id.uuidString, date: snap.date, value: snap.value))
        }

        if let last = points.last, abs(last.value - wallet.currentBalance) >= 1 {
            points.append(ValuePoint(id: "current", date: .now, value: wallet.currentBalance))
        } else if points.count == 1 {
            points.append(ValuePoint(id: "now", date: .now, value: wallet.currentBalance))
        }
        return points
    }

    private var profitLossColor: Color {
        if wallet.profitLossAmount > 0 {
            return KepingTheme.income
        } else if wallet.profitLossAmount < 0 {
            return KepingTheme.expense
        }
        return .secondary
    }

    var body: some View {
        List {
            summarySection

            if wallet.isInvestment || !wallet.valueSnapshots.isEmpty {
                performanceChartSection
            }

            if wallet.isCreditCard {
                creditCardCycleSection
            }

            Section("Aksi Saldo") {
                Button {
                    actualBalanceInput = wallet.isCreditCard ? wallet.creditUsed : wallet.currentBalance
                    editBalanceNote = wallet.isInvestment ? "Update nilai investasi" : "Edit saldo"
                    showingEditBalanceSheet = true
                } label: {
                    Label("Edit Saldo", systemImage: "slider.horizontal.3")
                }
            }

            transactionsSection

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
        .sheet(isPresented: $showingEditBalanceSheet) {
            editBalanceSheet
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

    private var summarySection: some View {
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

                    if wallet.initialBalance > 0 && (wallet.isInvestment || abs(wallet.profitLossAmount) >= 1) {
                        let sign = wallet.profitLossPercentage > 0 ? "+" : ""
                        let statusLabel = wallet.profitLossAmount >= 0 ? "Keuntungan" : "Kerugian"
                        HStack(spacing: 6) {
                            Text("\(statusLabel) dari saldo awal:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(CurrencyFormatter.format(wallet.profitLossAmount, showSign: true)) (\(sign)\(String(format: "%.1f%%", wallet.profitLossPercentage)))")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(profitLossColor)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var performanceChartSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Saldo Awal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(CurrencyFormatter.format(wallet.initialBalance))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(wallet.profitLossAmount >= 0 ? "Keuntungan" : "Kerugian")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        let sign = wallet.profitLossPercentage > 0 ? "+" : ""
                        Text("\(sign)\(String(format: "%.1f%%", wallet.profitLossPercentage))")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(profitLossColor)
                    }
                }

                Chart(valueChartPoints) { point in
                    AreaMark(
                        x: .value("Tanggal", point.date),
                        y: .value("Nilai", point.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [profitLossColor.opacity(0.22), profitLossColor.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Tanggal", point.date),
                        y: .value("Nilai", point.value)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    .foregroundStyle(profitLossColor)

                    PointMark(
                        x: .value("Tanggal", point.date),
                        y: .value("Nilai", point.value)
                    )
                    .symbolSize(24)
                    .foregroundStyle(profitLossColor)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let num = value.as(Double.self) {
                                Text(CurrencyFormatter.compact(num))
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 190)
                .padding(.top, 4)
            }
            .padding(.vertical, 4)
        } header: {
            Text(wallet.isInvestment ? "Perkembangan Nilai Investasi" : "Grafik Perubahan Saldo")
        } footer: {
            Text("Gunakan Edit Saldo secara berkala untuk mencatat perkembangan nilai terbaru dan melihat persentase keuntungan atau kerugian.")
        }
    }

    private var creditCardCycleSection: some View {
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

    private var transactionsSection: some View {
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
    }

    private var editBalanceSheet: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(
                        wallet.isCreditCard ? "Pemakaian Tercatat" : "Saldo Tercatat",
                        value: CurrencyFormatter.format(wallet.isCreditCard ? wallet.creditUsed : wallet.currentBalance)
                    )
                    CurrencyTextField(
                        title: wallet.isCreditCard ? "Pemakaian Aktual" : "Saldo Aktual Terbaru",
                        amount: $actualBalanceInput
                    )

                    if !wallet.isCreditCard && wallet.initialBalance > 0 {
                        let previewDiff = actualBalanceInput - wallet.initialBalance
                        let previewPct = (previewDiff / wallet.initialBalance) * 100.0
                        let sign = previewPct > 0 ? "+" : ""
                        LabeledContent(previewDiff >= 0 ? "Estimasi Keuntungan" : "Estimasi Kerugian") {
                            Text("\(CurrencyFormatter.format(previewDiff, showSign: true)) (\(sign)\(String(format: "%.1f%%", previewPct)))")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(previewDiff >= 0 ? KepingTheme.income : KepingTheme.expense)
                        }
                    }
                } header: {
                    Text(wallet.isInvestment ? "Perbarui Nilai Portofolio" : "Sesuaikan dengan Saldo Asli")
                } footer: {
                    Text("Selisih akan dicatat otomatis sebagai penyesuaian saldo dan direkam ke grafik perkembangan tanpa merusak riwayat transaksi.")
                }

                Section("Catatan") {
                    TextField("Catatan edit saldo", text: $editBalanceNote)
                }
            }
            .navigationTitle("Edit Saldo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { showingEditBalanceSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        applyEditBalance()
                        showingEditBalanceSheet = false
                    }
                }
            }
        }
    }

    private func applyEditBalance() {
        let targetBalance = wallet.isCreditCard ? -abs(actualBalanceInput) : actualBalanceInput
        let diff = targetBalance - wallet.currentBalance
        let cleanNote = editBalanceNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Edit saldo"
            : editBalanceNote.trimmingCharacters(in: .whitespacesAndNewlines)

        if abs(diff) >= 1 {
            let adjustment = Transaction(
                amount: abs(diff),
                type: diff > 0 ? .income : .expense,
                date: .now,
                note: cleanNote,
                isAdjustment: true,
                wallet: wallet
            )
            modelContext.insert(adjustment)
        }

        let snapshot = WalletValueSnapshot(
            date: .now,
            value: targetBalance,
            note: cleanNote,
            wallet: wallet
        )
        modelContext.insert(snapshot)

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
