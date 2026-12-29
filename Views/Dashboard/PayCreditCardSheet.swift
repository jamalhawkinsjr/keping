import SwiftData
import SwiftUI

struct PayCreditCardSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]

    let creditCard: Wallet

    @State private var selectedSourceID: UUID?
    @State private var amount: Double = 0
    @State private var date: Date = .now
    @State private var note: String = ""

    private var sourceWallets: [Wallet] {
        wallets.filter { !$0.isCreditCard && $0.id != creditCard.id }
    }

    private var selectedSource: Wallet? {
        sourceWallets.first { $0.id == selectedSourceID }
    }

    private var canSubmit: Bool {
        selectedSource != nil && amount > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Ringkasan Tagihan") {
                    LabeledContent("Kartu Kredit", value: creditCard.name)
                    LabeledContent("Pemakaian Saat Ini", value: CurrencyFormatter.format(creditCard.creditUsed))
                }

                if sourceWallets.isEmpty {
                    Section {
                        Text("Tambahkan minimal satu rekening bank, tunai, atau e-wallet sebagai sumber pembayaran.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("Detail Pembayaran") {
                        Picker("Bayar Dari", selection: $selectedSourceID) {
                            ForEach(sourceWallets) { wallet in
                                Text("\(wallet.name) (\(CurrencyFormatter.format(wallet.currentBalance)))")
                                    .tag(Optional(wallet.id))
                            }
                        }

                        CurrencyTextField(title: "Nominal Pembayaran", amount: $amount)

                        DatePicker("Tanggal", selection: $date, displayedComponents: [.date, .hourAndMinute])

                        TextField("Catatan (opsional)", text: $note)
                    }
                }
            }
            .navigationTitle("Bayar Tagihan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bayar") {
                        guard let source = selectedSource else { return }
                        CreditCardService.payBill(
                            creditCard: creditCard,
                            from: source,
                            amount: amount,
                            date: date,
                            note: note,
                            in: modelContext
                        )
                        HapticManager.notify(.success)
                        dismiss()
                    }
                    .disabled(!canSubmit)
                }
            }
            .onAppear {
                amount = creditCard.creditUsed
                selectedSourceID = sourceWallets.first?.id
            }
        }
    }
}
