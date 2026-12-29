import PhotosUI
import SwiftData
import SwiftUI

struct TransactionFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Category.name) private var categories: [Category]

    var transactionToEdit: Transaction?
    var duplicateFrom: Transaction?
    var prefill: ParsedReceiptData?

    @State private var type: TransactionType = .expense
    @State private var amount: Double = 0
    @State private var adminFee: Double = 0
    @State private var selectedWalletID: UUID?
    @State private var selectedDestinationWalletID: UUID?
    @State private var selectedCategoryID: UUID?
    @State private var date: Date = .now
    @State private var note: String = ""
    @State private var receiptFilename: String?
    @State private var originalReceiptFilename: String?
    @State private var pendingImageData: Data?
    @State private var receiptImage: UIImage?
    @State private var selectedPhotoItem: PhotosPickerItem?

    @State private var makeRecurring: Bool = false
    @State private var recurrenceFrequency: RecurrenceFrequency = .monthly

    private var filteredCategories: [Category] {
        let kind: CategoryKind = type == .income ? .income : .expense
        return categories.filter { $0.kind == kind }
    }

    private var availableDestinationWallets: [Wallet] {
        wallets.filter { $0.id != selectedWalletID }
    }

    private var isValid: Bool {
        guard amount > 0, selectedWalletID != nil else { return false }
        if type == .transfer {
            return selectedDestinationWalletID != nil && selectedDestinationWalletID != selectedWalletID
        }
        return true
    }

    private var formTitle: String {
        if transactionToEdit != nil { return "Ubah Transaksi" }
        if prefill != nil { return "Review & Simpan" }
        if duplicateFrom != nil { return "Duplikasi Transaksi" }
        return "Tambah Transaksi"
    }

    var body: some View {
        NavigationStack {
            Form {
                if prefill != nil {
                    Section {
                        Label("Data diisi otomatis dari hasil scan struk. Periksa kembali sebelum menyimpan.", systemImage: "doc.viewfinder")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Picker("Tipe Transaksi", selection: $type) {
                        ForEach(TransactionType.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: type) { _, _ in
                        syncDefaultCategory()
                        syncDefaultDestinationWallet()
                    }

                    CurrencyTextField(title: "Nominal", amount: $amount)

                    if type == .transfer {
                        CurrencyTextField(title: "Biaya Admin (opsional, mis. 2.500)", amount: $adminFee)
                    }
                }

                Section("Dompet & Kategori") {
                    if wallets.isEmpty {
                        Text("Belum ada dompet. Buat dompet terlebih dahulu di tab Dashboard.")
                            .font(.subheadline)
                            .foregroundStyle(KepingTheme.expense)
                    } else {
                        Picker(type == .transfer ? "Dompet Asal" : "Dompet", selection: $selectedWalletID) {
                            ForEach(wallets) { wallet in
                                Text(wallet.name).tag(Optional(wallet.id))
                            }
                        }
                        .onChange(of: selectedWalletID) { _, _ in
                            syncDefaultDestinationWallet()
                        }

                        if type == .transfer {
                            Picker("Dompet Tujuan", selection: $selectedDestinationWalletID) {
                                ForEach(availableDestinationWallets) { wallet in
                                    Text(wallet.name).tag(Optional(wallet.id))
                                }
                            }
                        } else {
                            Picker("Kategori", selection: $selectedCategoryID) {
                                Text("Tanpa Kategori").tag(Optional<UUID>.none)
                                ForEach(filteredCategories) { category in
                                    Label(category.name, systemImage: category.iconName)
                                        .tag(Optional(category.id))
                                }
                            }
                        }
                    }
                }

                Section("Detail") {
                    DatePicker("Tanggal & Jam", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    TextField("Catatan atau nama merchant", text: $note)
                }

                Section("Lampiran Struk / Screenshot") {
                    if let image = receiptImage {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button("Hapus Lampiran", role: .destructive) {
                                receiptFilename = nil
                                pendingImageData = nil
                                receiptImage = nil
                            }
                            .font(.subheadline)
                        }
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label(
                            receiptImage == nil ? "Lampirkan Foto Struk" : "Ganti Foto Struk",
                            systemImage: "photo"
                        )
                    }
                    .onChange(of: selectedPhotoItem) { _, newItem in
                        guard let newItem else { return }
                        Task {
                            if let data = try? await newItem.loadTransferable(type: Data.self),
                               let image = UIImage(data: data) {
                                pendingImageData = data
                                receiptImage = image
                            }
                        }
                    }
                }

                if transactionToEdit == nil {
                    Section {
                        Toggle("Jadikan Transaksi Berulang", isOn: $makeRecurring)
                        if makeRecurring {
                            Picker("Jadwal", selection: $recurrenceFrequency) {
                                ForEach(RecurrenceFrequency.allCases) { freq in
                                    Text(freq.rawValue).tag(freq)
                                }
                            }
                        }
                    } footer: {
                        if makeRecurring {
                            Text("Transaksi berikutnya akan dibuat otomatis saat jatuh tempo ketika Keping dibuka.")
                        }
                    }
                }
            }
            .navigationTitle(formTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        if transactionToEdit == nil, let tempFile = prefill?.receiptFilename {
                            ReceiptImageStore.delete(filename: tempFile)
                        }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        save()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear {
                loadInitialValues()
            }
        }
    }

    private func loadInitialValues() {
        if let tx = transactionToEdit {
            type = tx.type
            amount = tx.amount
            adminFee = tx.adminFee
            selectedWalletID = tx.wallet?.id
            selectedDestinationWalletID = tx.destinationWallet?.id
            selectedCategoryID = tx.category?.id
            date = tx.date
            note = tx.note
            receiptFilename = tx.receiptFilename
            originalReceiptFilename = tx.receiptFilename
            if let file = tx.receiptFilename {
                receiptImage = ReceiptImageStore.load(filename: file)
            }
        } else if let source = duplicateFrom {
            type = source.type
            amount = source.amount
            adminFee = source.adminFee
            selectedWalletID = source.wallet?.id
            selectedDestinationWalletID = source.destinationWallet?.id
            selectedCategoryID = source.category?.id
            date = .now
            note = source.note
        } else if let parsed = prefill {
            type = parsed.transactionType
            amount = parsed.amount ?? 0
            adminFee = parsed.adminFee ?? 0
            date = parsed.date ?? .now
            note = parsed.merchant
            receiptFilename = parsed.receiptFilename
            originalReceiptFilename = parsed.receiptFilename
            if let file = parsed.receiptFilename {
                receiptImage = ReceiptImageStore.load(filename: file)
            }

            if let walletHint = parsed.suggestedWalletHint?.lowercased(),
               let matchedWallet = wallets.first(where: { $0.name.lowercased().contains(walletHint) }) {
                selectedWalletID = matchedWallet.id
            } else {
                selectedWalletID = wallets.first?.id
            }

            if let categoryHint = parsed.suggestedCategoryHint?.lowercased(),
               let matchedCategory = filteredCategories.first(where: { $0.name.lowercased() == categoryHint }) {
                selectedCategoryID = matchedCategory.id
            } else {
                syncDefaultCategory()
            }
            syncDefaultDestinationWallet()
        } else {
            selectedWalletID = wallets.first?.id
            syncDefaultCategory()
            syncDefaultDestinationWallet()
        }
    }

    private func syncDefaultCategory() {
        guard type != .transfer else {
            selectedCategoryID = nil
            return
        }
        if let current = selectedCategoryID, filteredCategories.contains(where: { $0.id == current }) {
            return
        }
        selectedCategoryID = filteredCategories.first?.id
    }

    private func syncDefaultDestinationWallet() {
        guard type == .transfer else { return }
        if let dest = selectedDestinationWalletID, dest != selectedWalletID {
            return
        }
        selectedDestinationWalletID = availableDestinationWallets.first?.id
    }

    private func save() {
        let wallet = wallets.first { $0.id == selectedWalletID }
        let destWallet = type == .transfer ? wallets.first { $0.id == selectedDestinationWalletID } : nil
        let category = type == .transfer ? nil : categories.first { $0.id == selectedCategoryID }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveAdminFee = type == .transfer ? max(0, adminFee) : 0

        var finalReceiptFilename = receiptFilename
        if let newData = pendingImageData {
            if let saved = ReceiptImageStore.saveData(newData) {
                if let oldFile = originalReceiptFilename {
                    ReceiptImageStore.delete(filename: oldFile)
                }
                finalReceiptFilename = saved
            }
        } else if finalReceiptFilename == nil, let oldFile = originalReceiptFilename {
            ReceiptImageStore.delete(filename: oldFile)
        }

        if let tx = transactionToEdit {
            tx.type = type
            tx.amount = amount
            tx.adminFee = effectiveAdminFee
            tx.wallet = wallet
            tx.destinationWallet = destWallet
            tx.category = category
            tx.date = date
            tx.note = trimmedNote
            tx.receiptFilename = finalReceiptFilename
        } else {
            let newTx = Transaction(
                amount: amount,
                adminFee: effectiveAdminFee,
                type: type,
                date: date,
                note: trimmedNote,
                receiptFilename: finalReceiptFilename,
                wallet: wallet,
                destinationWallet: destWallet,
                category: category
            )
            modelContext.insert(newTx)

            if makeRecurring {
                let nextDate = recurrenceFrequency.nextDate(after: date)
                let title = trimmedNote.isEmpty ? (category?.name ?? type.rawValue) : trimmedNote
                let rule = RecurringTransaction(
                    title: title,
                    amount: amount,
                    type: type,
                    frequency: recurrenceFrequency,
                    nextDueDate: nextDate,
                    note: trimmedNote,
                    wallet: wallet,
                    destinationWallet: destWallet,
                    category: category
                )
                modelContext.insert(rule)
            }
        }

        try? modelContext.save()
        HapticManager.notify(.success)
        dismiss()
    }
}
