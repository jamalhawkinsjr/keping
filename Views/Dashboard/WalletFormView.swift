import SwiftData
import SwiftUI

struct WalletFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var walletToEdit: Wallet?

    @State private var name: String = ""
    @State private var type: WalletType = .bank
    @State private var iconName: String = WalletType.bank.defaultIcon
    @State private var colorHex: String = KepingTheme.presetHexColors[0]
    @State private var initialBalance: Double = 0
    @State private var excludeFromNetWorth: Bool = false
    @State private var creditLimit: Double = 0
    @State private var statementDay: Int = 20
    @State private var dueDay: Int = 5

    private let iconOptions = [
        "banknote",
        "building.columns",
        "creditcard",
        "iphone.radiowaves.left.and.right",
        "tray.full",
        "chart.line.uptrend.xyaxis",
        "wallet.pass",
        "briefcase",
        "house"
    ]

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var initialBalancePlaceholder: String {
        switch type {
        case .creditCard: return "Tagihan Awal (opsional)"
        case .investment: return "Modal / Saldo Awal"
        default: return "Saldo Awal"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Informasi Dompet") {
                    TextField("Nama dompet (mis. BCA, Bibit, Saham, GoPay)", text: $name)

                    Picker("Tipe Dompet", selection: $type) {
                        ForEach(WalletType.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .onChange(of: type) { _, newType in
                        if walletToEdit == nil {
                            iconName = newType.defaultIcon
                        }
                    }

                    CurrencyTextField(
                        title: initialBalancePlaceholder,
                        amount: $initialBalance
                    )

                    Toggle("Kecualikan dari Total Net Worth", isOn: $excludeFromNetWorth)
                }

                if type == .creditCard {
                    Section {
                        CurrencyTextField(title: "Limit Kredit", amount: $creditLimit)

                        Picker("Tanggal Cetak Tagihan", selection: $statementDay) {
                            ForEach(1...28, id: \.self) { day in
                                Text("Tanggal \(day)").tag(day)
                            }
                        }

                        Picker("Tanggal Jatuh Tempo", selection: $dueDay) {
                            ForEach(1...28, id: \.self) { day in
                                Text("Tanggal \(day)").tag(day)
                            }
                        }
                    } header: {
                        Text("Siklus Kartu Kredit")
                    } footer: {
                        Text("Keping akan menjadwalkan pengingat lokal otomatis pada H-3 dan hari H jatuh tempo.")
                    }
                }

                Section("Ikon & Warna") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(iconOptions, id: \.self) { symbol in
                                Button {
                                    iconName = symbol
                                    HapticManager.selection()
                                } label: {
                                    Image(systemName: symbol)
                                        .font(.title3)
                                        .frame(width: 44, height: 44)
                                        .background(
                                            iconName == symbol ? Color(hex: colorHex).opacity(0.18) : Color(.tertiarySystemFill),
                                            in: RoundedRectangle(cornerRadius: 10)
                                        )
                                        .foregroundStyle(iconName == symbol ? Color(hex: colorHex) : .primary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(symbol)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(KepingTheme.presetHexColors, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                    HapticManager.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay {
                                            if colorHex == hex {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .frame(width: 44, height: 44)
                            }
                        }
                    }
                }
            }
            .navigationTitle(walletToEdit == nil ? "Tambah Dompet" : "Ubah Dompet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveWallet()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear {
                if let wallet = walletToEdit {
                    name = wallet.name
                    type = wallet.type
                    iconName = wallet.iconName
                    colorHex = wallet.colorHex
                    initialBalance = wallet.isCreditCard ? abs(wallet.initialBalance) : wallet.initialBalance
                    excludeFromNetWorth = wallet.excludeFromNetWorth
                    creditLimit = wallet.creditLimit ?? 0
                    statementDay = wallet.statementDay ?? 20
                    dueDay = wallet.dueDay ?? 5
                }
            }
        }
    }

    private func saveWallet() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let storedInitialBalance = type == .creditCard ? -abs(initialBalance) : initialBalance

        let targetWallet: Wallet
        if let wallet = walletToEdit {
            wallet.name = trimmedName
            wallet.type = type
            wallet.iconName = iconName
            wallet.colorHex = colorHex
            wallet.initialBalance = storedInitialBalance
            wallet.excludeFromNetWorth = excludeFromNetWorth
            wallet.creditLimit = type == .creditCard ? creditLimit : nil
            wallet.statementDay = type == .creditCard ? statementDay : nil
            wallet.dueDay = type == .creditCard ? dueDay : nil
            targetWallet = wallet
        } else {
            let newWallet = Wallet(
                name: trimmedName,
                type: type,
                iconName: iconName,
                colorHex: colorHex,
                initialBalance: storedInitialBalance,
                excludeFromNetWorth: excludeFromNetWorth,
                creditLimit: type == .creditCard ? creditLimit : nil,
                statementDay: type == .creditCard ? statementDay : nil,
                dueDay: type == .creditCard ? dueDay : nil
            )
            modelContext.insert(newWallet)
            targetWallet = newWallet
        }

        try? modelContext.save()
        HapticManager.notify(.success)

        let walletID = targetWallet.id
        let walletName = targetWallet.name
        let isCard = targetWallet.isCreditCard
        let cardDueDay = targetWallet.dueDay

        Task {
            await LocalNotificationService.shared.scheduleCreditCardReminders(
                walletID: walletID,
                walletName: walletName,
                isCreditCard: isCard,
                dueDay: cardDueDay
            )
        }
        dismiss()
    }
}
