import PhotosUI
import SwiftData
import SwiftUI
import UIKit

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
    @State private var receiptFilename: String?

    @State private var participants: [SplitParticipant] = []
    @State private var newFriendName: String = ""

    @State private var items: [SplitLineItem] = []
    @State private var newItemName: String = ""
    @State private var newItemAmount: Double = 0

    @State private var taxAmount: Double = 0
    @State private var serviceChargeAmount: Double = 0
    @State private var discountAmount: Double = 0
    @State private var scannedReceiptTotal: Double?
    @State private var editingItem: SplitLineItem?

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var isScanning = false
    @State private var scanError: String?

    private var expenseCategories: [Category] {
        categories.filter { $0.kind == .expense }
    }

    private var shares: [SplitShareResult] {
        SplitBillService.calculateShares(
            items: items,
            participants: participants,
            tax: taxAmount,
            serviceCharge: serviceChargeAmount,
            discount: discountAmount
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
                scanSection
                detailSection
                participantsSection
                itemsSection
                chargesSection
                summarySection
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
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await scanFromPhotoItem(newItem)
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                SplitCameraPickerView { image in
                    Task {
                        await scanImage(image, rawData: image.jpegData(compressionQuality: 0.85))
                    }
                }
                .ignoresSafeArea()
            }
            .sheet(item: $editingItem) { target in
                EditSplitItemSheet(item: target) { updatedName, updatedAmount in
                    if let idx = items.firstIndex(where: { $0.id == target.id }) {
                        items[idx].name = updatedName
                        items[idx].amount = updatedAmount
                    }
                }
            }
        }
    }

    private var scanSection: some View {
        Section {
            if isScanning {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Membaca item & pajak dari struk...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } else {
                HStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            scanError = nil
                            showingCamera = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "camera.fill")
                                Text("Kamera")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(KepingTheme.accent, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.viewfinder")
                            Text("Pilih Struk")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(KepingTheme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(KepingTheme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 2)
            }

            if let scanError {
                Text(scanError)
                    .font(.caption)
                    .foregroundStyle(KepingTheme.expense)
            }
        } header: {
            Text("Scan Struk Otomatis")
        } footer: {
            Text("Foto struk restoran akan dibaca offline untuk mengisi daftar item, pajak, dan service charge.")
        }
    }

    private var detailSection: some View {
        Section("Detail Tagihan") {
            TextField("Nama tempat atau acara", text: $title)
            DatePicker("Tanggal", selection: $date, displayedComponents: [.date, .hourAndMinute])

            if wallets.isEmpty {
                Text("Tambahkan dompet terlebih dahulu di tab Dashboard.")
                    .font(.subheadline)
                    .foregroundStyle(KepingTheme.expense)
            } else {
                Picker("Dibayar Dari", selection: $selectedWalletID) {
                    ForEach(wallets) { wallet in
                        Text(wallet.name).tag(Optional(wallet.id))
                    }
                }
            }

            Picker("Kategori", selection: $selectedCategoryID) {
                Text("Tanpa Kategori").tag(Optional<UUID>.none)
                ForEach(expenseCategories) { category in
                    Text(category.name).tag(Optional(category.id))
                }
            }
        }
    }

    private var participantsSection: some View {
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
    }

    private var itemsSection: some View {
        Section {
            ForEach($items) { $item in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Button {
                            editingItem = item
                        } label: {
                            HStack(spacing: 4) {
                                Text(item.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                Image(systemName: "pencil")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        if let multiQty = Self.parseMultiQuantity(item.name) {
                            Button("Pecah \(multiQty.count)x") {
                                splitMultiQuantityItem(item, count: multiQty.count, unitName: multiQty.unitName)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(KepingTheme.accent)
                            .buttonStyle(.plain)
                        }
                        Button {
                            editingItem = item
                        } label: {
                            Text(CurrencyFormatter.format(item.amount))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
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
            Text("Ketuk nama/harga item untuk mengubah, atau ketuk nama peserta untuk membagi porsi. Item tanpa pilihan akan dibagi rata.")
        }
    }

    private var chargesSection: some View {
        Section("Pajak, Layanan & Diskon (Proporsional)") {
            CurrencyTextField(title: "Pajak (PB1 / PPN)", amount: $taxAmount)
            CurrencyTextField(title: "Service / Ongkir", amount: $serviceChargeAmount)
            CurrencyTextField(title: "Diskon / Promo", amount: $discountAmount)
        }
    }

    private var summarySection: some View {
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

            if let receiptTotal = scannedReceiptTotal, receiptTotal > 0 {
                let diff = grandTotal - receiptTotal
                let isMatched = abs(diff) <= 50
                HStack(spacing: 8) {
                    Image(systemName: isMatched ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(isMatched ? KepingTheme.income : .orange)
                    if isMatched {
                        Text("Cocok dengan total struk (\(CurrencyFormatter.format(receiptTotal)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Selisih \(CurrencyFormatter.format(abs(diff))) dari total struk (\(CurrencyFormatter.format(receiptTotal)))")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private func setupInitialState() {
        guard participants.isEmpty else { return }
        let me = SplitParticipant(name: "Saya", isSelf: true)
        let friend = SplitParticipant(name: "Teman 1", isSelf: false)
        participants = [me, friend]

        if let parsed = prefill {
            applyParsedReceipt(parsed)
        } else {
            selectedWalletID = wallets.first?.id
            selectedCategoryID = expenseCategories.first(where: { $0.name == "Makan & Minum" })?.id ?? expenseCategories.first?.id
        }
    }

    private func applyParsedReceipt(_ parsed: ParsedReceiptData) {
        let allIDs = Set(participants.map(\.id))
        title = parsed.merchant.isEmpty ? "Makan Bareng" : parsed.merchant
        date = parsed.date ?? .now
        taxAmount = parsed.taxAmount ?? 0
        serviceChargeAmount = parsed.serviceChargeAmount ?? 0
        discountAmount = parsed.discountAmount ?? 0
        scannedReceiptTotal = parsed.amount
        receiptFilename = parsed.receiptFilename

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
        } else if selectedWalletID == nil {
            selectedWalletID = wallets.first?.id
        }

        if let catHint = parsed.suggestedCategoryHint?.lowercased(),
           let matchedCat = expenseCategories.first(where: { $0.name.lowercased() == catHint }) {
            selectedCategoryID = matchedCat.id
        } else if selectedCategoryID == nil {
            selectedCategoryID = expenseCategories.first(where: { $0.name == "Makan & Minum" })?.id ?? expenseCategories.first?.id
        }
    }

    @MainActor
    private func scanFromPhotoItem(_ item: PhotosPickerItem) async {
        isScanning = true
        scanError = nil
        defer { isScanning = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            scanError = "Gambar gagal dimuat dari galeri."
            HapticManager.notify(.error)
            return
        }

        await scanImage(image, rawData: data)
    }

    @MainActor
    private func scanImage(_ image: UIImage, rawData: Data?) async {
        isScanning = true
        scanError = nil
        defer { isScanning = false }

        let savedFile = rawData.flatMap { ReceiptImageStore.saveData($0) } ?? ReceiptImageStore.save(image)
        do {
            var parsed = try await ReceiptParserService.shared.parse(image: image)
            parsed.receiptFilename = savedFile
            applyParsedReceipt(parsed)
            HapticManager.notify(.success)
        } catch {
            scanError = error.localizedDescription
            HapticManager.notify(.error)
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

    private static func parseMultiQuantity(_ name: String) -> (count: Int, unitName: String)? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let regex = try? NSRegularExpression(pattern: #"^(\d{1,2})\s*[xX]\s+(.+)$"#),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
              let qtyRange = Range(match.range(at: 1), in: trimmed),
              let titleRange = Range(match.range(at: 2), in: trimmed),
              let count = Int(trimmed[qtyRange]),
              count >= 2 && count <= 20 else {
            return nil
        }
        let unitName = String(trimmed[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !unitName.isEmpty else { return nil }
        return (count, unitName)
    }

    private func splitMultiQuantityItem(_ item: SplitLineItem, count: Int, unitName: String) {
        guard let index = items.firstIndex(where: { $0.id == item.id }), count >= 2 else { return }
        let total = item.amount.rounded()
        let baseUnit = floor(total / Double(count))
        let remainder = total - (baseUnit * Double(count))

        let expanded: [SplitLineItem] = (0..<count).map { idx in
            let amount = idx == 0 ? baseUnit + remainder : baseUnit
            return SplitLineItem(
                name: "\(unitName) (\(idx + 1)/\(count))",
                amount: amount,
                assignedParticipantIDs: item.assignedParticipantIDs
            )
        }
        items.replaceSubrange(index...index, with: expanded)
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
            receiptFilename: receiptFilename,
            shares: shares,
            in: modelContext
        )
        HapticManager.notify(.success)
        dismiss()
    }
}

private struct SplitCameraPickerView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImagePicked: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: SplitCameraPickerView

        init(_ parent: SplitCameraPickerView) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

private struct EditSplitItemSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var amount: Double

    let onSave: (String, Double) -> Void

    init(item: SplitLineItem, onSave: @escaping (String, Double) -> Void) {
        _name = State(initialValue: item.name)
        _amount = State(initialValue: item.amount)
        self.onSave = onSave
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && amount > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detail Item") {
                    TextField("Nama item", text: $name)
                    CurrencyTextField(title: "Harga", amount: $amount)
                }
            }
            .navigationTitle("Ubah Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleaned.isEmpty, amount > 0 else { return }
                        onSave(cleaned, amount)
                        HapticManager.impact(.light)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

