import SwiftData
import SwiftUI

struct SplitBillSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]
    @Query(sort: \Category.name) private var categories: [Category]

    var prefill: ParsedReceiptData?

    @State private var title: String = ""
    @State private var date: Date = .now
    @State private var selectedWalletID: UUID?
    @State private var selectedCategoryID: UUID?

    @State private var participants: [SplitParticipant] = []
    @State private var newFriendName: String = ""

    @State private var items: [SplitLineItem] = []
    @State private var newItemName: String = ""
    @State private var newItemAmount: Double = 0

    @State private var taxAmount: Double = 0
    @State private var serviceChargeAmount: Double = 0

    private var expenseCategories: [Category] {
        categories.filter { $0.kind == .expense }
    }

    private var shares: [SplitShareResult] {
        SplitBillService.calculateShares(
            items: items,
            participants: participants,
            tax: taxAmount,
            serviceCharge: serviceChargeAmount
        )
    }

    private var grandTotal: Double {
        shares.reduce(0.0) { $0 + $1.total }
    }

    private var canSave: Bool {
        selectedWalletID != nil && grandTotal > 0 && participants.count >= 2
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detail Tagihan") {
                    TextField("Nama tempat atau acara", text: $title)
                    DatePicker("Tanggal", selection: $date, displayedComponents: [.date, .hourAndMinute])

                    if wallets.isEmpty {
                        Text("Tambahkan dompet terlebih dahulu di tab Dashboard.")
                            .font(.subheadline)
                            .foregroundStyle(KepingTheme.expense)
                    } else {
                        Picker("Dibayar Menggunakan", selection: $selectedWalletID) {
                            ForEach(wallets) { wallet in
                                Text(wallet.name).tag(Optional(wallet.id))
                            }
                        }
                    }

                    Picker("Kategori Porsi Saya", selection: $selectedCategoryID) {
                        Text("Tanpa Kategori").tag(Optional<UUID>.none)
                        ForEach(expenseCategories) { category in
                            Label(category.name, systemImage: category.iconName)
                                .tag(Optional(category.id))
                        }
                    }
                }

                Section {
                    ForEach(participants) { person in
                        HStack {
                            Text(person.name)
                                .font(.body.weight(person.isSelf ? .semibold : .regular))
                            if person.isSelf {
                                Text("Pengeluaran Anda")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !person.isSelf {
                                Button(role: .destructive) {
                                    removeParticipant(person)
                                } label: {
                                    Image(systemName: "minus.circle")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(KepingTheme.expense)
                            }
                        }
                    }

                    HStack {
                        TextField("Tambah nama teman", text: $newFriendName)
                        Button("Tambah") {
                            addFriend()
                        }
                        .disabled(newFriendName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("Peserta (\(participants.count))")
                }

                Section {
                    ForEach($items) { $item in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(item.name)
                                    .font(.body.weight(.medium))
                                Spacer()
                                Text(CurrencyFormatter.format(item.amount))
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(participants) { person in
                                        let isSelected = item.assignedParticipantIDs.contains(person.id)
                                        Button {
                                            if isSelected {
                                                item.assignedParticipantIDs.remove(person.id)
                                            } else {
                                                item.assignedParticipantIDs.insert(person.id)
                                            }
                                            HapticManager.selection()
                                        } label: {
                                            Text(person.name)
                                                .font(.caption.weight(.medium))
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(
                                                    isSelected ? KepingTheme.accent : Color(.tertiarySystemFill),
                                                    in: Capsule()
                                                )
                                                .foregroundStyle(isSelected ? .white : .primary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { offsets in
                        items.remove(atOffsets: offsets)
                    }

                    VStack(spacing: 8) {
                        TextField("Nama menu / item", text: $newItemName)
                        HStack {
                            CurrencyTextField(title: "Harga item", amount: $newItemAmount)
                            Button("Tambah") {
                                addItem()
                            }
                            .disabled(newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || newItemAmount <= 0)
                        }
                    }
                } header: {
                    Text("Daftar Item")
                } footer: {
                    Text("Ketuk nama peserta pada tiap item untuk membagi porsi. Item tanpa pilihan akan dibagi rata.")
                }

                Section("Pajak & Service Charge (Proporsional)") {
                    CurrencyTextField(title: "Pajak (PB1 / PPN)", amount: $taxAmount)
                    CurrencyTextField(title: "Service Charge", amount: $serviceChargeAmount)
                }

                Section("Ringkasan Pembagian") {
                    ForEach(shares) { share in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(share.participant.name)
                                    .font(.body.weight(.medium))
                                Text(share.participant.isSelf ? "Masuk Pengeluaran" : "Masuk Talangan / Piutang")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(CurrencyFormatter.format(share.total))
                                .font(.body.weight(.semibold).monospacedDigit())
                                .foregroundStyle(share.participant.isSelf ? KepingTheme.expense : KepingTheme.accent)
                        }
                    }

                    LabeledContent("Total Tagihan") {
                        Text(CurrencyFormatter.format(grandTotal))
                            .font(.body.weight(.bold).monospacedDigit())
                    }
                }
            }
            .navigationTitle("Split Bill & Talangan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveSplitBill()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                setupInitialState()
            }
        }
    }

    private func setupInitialState() {
        guard participants.isEmpty else { return }
        let me = SplitParticipant(name: "Saya", isSelf: true)
        let friend = SplitParticipant(name: "Teman 1", isSelf: false)
        participants = [me, friend]
        let allIDs: Set<UUID> = [me.id, friend.id]

        if let parsed = prefill {
            title = parsed.merchant.isEmpty ? "Makan Bareng" : parsed.merchant
            date = parsed.date ?? .now
            taxAmount = parsed.taxAmount ?? 0
            serviceChargeAmount = parsed.serviceChargeAmount ?? 0

            if !parsed.lineItems.isEmpty {
                items = parsed.lineItems.map {
                    SplitLineItem(name: $0.name, amount: $0.amount, assignedParticipantIDs: allIDs)
                }
            } else if let total = parsed.amount, total > 0 {
                items = [SplitLineItem(name: "Total Struk", amount: total, assignedParticipantIDs: allIDs)]
            }

            if let hint = parsed.suggestedWalletHint?.lowercased(),
               let matchedWallet = wallets.first(where: { $0.name.lowercased().contains(hint) }) {
                selectedWalletID = matchedWallet.id
            } else {
                selectedWalletID = wallets.first?.id
            }

            if let catHint = parsed.suggestedCategoryHint?.lowercased(),
               let matchedCat = expenseCategories.first(where: { $0.name.lowercased() == catHint }) {
                selectedCategoryID = matchedCat.id
            } else {
                selectedCategoryID = expenseCategories.first(where: { $0.name == "Makan & Minum" })?.id ?? expenseCategories.first?.id
            }
        } else {
            selectedWalletID = wallets.first?.id
            selectedCategoryID = expenseCategories.first(where: { $0.name == "Makan & Minum" })?.id ?? expenseCategories.first?.id
        }
    }

    private func addFriend() {
        let trimmed = newFriendName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        participants.append(SplitParticipant(name: trimmed, isSelf: false))
        newFriendName = ""
        HapticManager.impact(.light)
    }

    private func removeParticipant(_ person: SplitParticipant) {
        participants.removeAll { $0.id == person.id }
        for index in items.indices {
            items[index].assignedParticipantIDs.remove(person.id)
        }
    }

    private func addItem() {
        let trimmed = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, newItemAmount > 0 else { return }
        let allIDs = Set(participants.map(\.id))
        items.append(SplitLineItem(name: trimmed, amount: newItemAmount, assignedParticipantIDs: allIDs))
        newItemName = ""
        newItemAmount = 0
        HapticManager.impact(.light)
    }

    private func saveSplitBill() {
        guard let wallet = wallets.first(where: { $0.id == selectedWalletID }) else { return }
        let category = expenseCategories.first(where: { $0.id == selectedCategoryID })

        SplitBillService.recordSplitBill(
            title: title,
            date: date,
            wallet: wallet,
            category: category,
            receiptFilename: prefill?.receiptFilename,
            shares: shares,
            in: modelContext
        )
        HapticManager.notify(.success)
        dismiss()
    }
}
