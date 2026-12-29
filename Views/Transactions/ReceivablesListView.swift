import SwiftData
import SwiftUI

struct ReceivablesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SplitReceivable.date, order: .reverse) private var receivables: [SplitReceivable]
    @Query(sort: \Wallet.createdAt) private var wallets: [Wallet]

    @State private var settlingItem: SplitReceivable?
    @State private var selectedWalletID: UUID?
    @State private var showingNewSplitSheet = false

    private var activeReceivables: [SplitReceivable] {
        receivables.filter { !$0.isSettled }
    }

    private var settledReceivables: [SplitReceivable] {
        receivables.filter(\.isSettled)
    }

    private var totalOutstanding: Double {
        activeReceivables.reduce(0.0) { $0 + $1.amount }
    }

    var body: some View {
        Group {
            if receivables.isEmpty {
                EmptyStateView(
                    title: "Belum Ada Talangan",
                    message: "Catat Split Bill dari hasil scan struk atau tombol tambah untuk melacak porsi teman yang belum lunas.",
                    systemImage: "person.2",
                    actionTitle: "Buat Split Bill"
                ) {
                    showingNewSplitSheet = true
                }
            } else {
                List {
                    if !activeReceivables.isEmpty {
                        Section {
                            LabeledContent("Total Belum Lunas") {
                                Text(CurrencyFormatter.format(totalOutstanding))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(KepingTheme.accent)
                            }
                        }

                        Section("Belum Lunas (\(activeReceivables.count))") {
                            ForEach(activeReceivables) { item in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.personName)
                                            .font(.body.weight(.semibold))
                                        Text("\(item.note) · \(item.date.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 6) {
                                        Text(CurrencyFormatter.format(item.amount))
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                        Button("Lunas") {
                                            selectedWalletID = item.sourceWallet?.id ?? wallets.first?.id
                                            settlingItem = item
                                        }
                                        .font(.caption.weight(.semibold))
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.mini)
                                        .tint(KepingTheme.accent)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .onDelete { offsets in
                                deleteItems(offsets, from: activeReceivables)
                            }
                        }
                    }

                    if !settledReceivables.isEmpty {
                        Section("Riwayat Lunas") {
                            ForEach(settledReceivables) { item in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.personName)
                                            .font(.body)
                                        Text("\(item.note) · Masuk ke \(item.settledWallet?.name ?? "Dompet")")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(CurrencyFormatter.format(item.amount))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .onDelete { offsets in
                                deleteItems(offsets, from: settledReceivables)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Talangan & Split Bill")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingNewSplitSheet = true
                } label: {
                    Label("Split Bill Baru", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingNewSplitSheet) {
            SplitBillSheet()
        }
        .sheet(item: $settlingItem) { item in
            NavigationStack {
                Form {
                    Section("Konfirmasi Pelunasan") {
                        LabeledContent("Dari", value: item.personName)
                        LabeledContent("Nominal", value: CurrencyFormatter.format(item.amount))
                        Picker("Masuk ke Dompet", selection: $selectedWalletID) {
                            ForEach(wallets) { wallet in
                                Text(wallet.name).tag(Optional(wallet.id))
                            }
                        }
                    } footer: {
                        Text("Saldo dompet tujuan akan bertambah otomatis tanpa mengubah statistik pemasukan bulanan.")
                    }
                }
                .navigationTitle("Tandai Lunas")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Batal") { settlingItem = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Konfirmasi Lunas") {
                            if let targetWallet = wallets.first(where: { $0.id == selectedWalletID }) {
                                SplitBillService.settle(receivable: item, into: targetWallet, in: modelContext)
                                HapticManager.notify(.success)
                            }
                            settlingItem = nil
                        }
                        .disabled(selectedWalletID == nil)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }

    private func deleteItems(_ offsets: IndexSet, from list: [SplitReceivable]) {
        for index in offsets {
            modelContext.delete(list[index])
        }
        try? modelContext.save()
        HapticManager.notify(.warning)
    }
}
