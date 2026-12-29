import SwiftUI

struct TransactionFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: TransactionListViewModel

    let wallets: [Wallet]
    let categories: [Category]

    var body: some View {
        NavigationStack {
            Form {
                Section("Tipe Transaksi") {
                    Picker("Tipe", selection: $viewModel.selectedType) {
                        Text("Semua Tipe").tag(Optional<TransactionType>.none)
                        ForEach(TransactionType.allCases) { type in
                            Text(type.rawValue).tag(Optional(type))
                        }
                    }
                }

                Section("Dompet & Kategori") {
                    Picker("Dompet", selection: $viewModel.selectedWalletID) {
                        Text("Semua Dompet").tag(Optional<UUID>.none)
                        ForEach(wallets) { wallet in
                            Text(wallet.name).tag(Optional(wallet.id))
                        }
                    }

                    Picker("Kategori", selection: $viewModel.selectedCategoryID) {
                        Text("Semua Kategori").tag(Optional<UUID>.none)
                        ForEach(categories) { category in
                            Text(category.name).tag(Optional(category.id))
                        }
                    }
                }

                Section("Rentang Tanggal") {
                    Toggle("Aktifkan Filter Tanggal", isOn: $viewModel.useDateFilter)
                    if viewModel.useDateFilter {
                        DatePicker("Dari", selection: $viewModel.startDate, displayedComponents: .date)
                        DatePicker("Sampai", selection: $viewModel.endDate, displayedComponents: .date)
                    }
                }

                if viewModel.hasActiveFilters {
                    Section {
                        Button("Reset Semua Filter", role: .destructive) {
                            viewModel.resetFilters()
                        }
                    }
                }
            }
            .navigationTitle("Filter Transaksi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terapkan") { dismiss() }
                }
            }
        }
    }
}
