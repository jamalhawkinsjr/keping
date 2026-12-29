import SwiftData
import SwiftUI

struct ExportCSVSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var period: ExportPeriod = .monthly
    @State private var customStart: Date = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
    @State private var customEnd: Date = .now
    @State private var delimiter: CSVDelimiter = .comma
    @State private var generatedURL: URL?
    @State private var errorMessage: String?

    private var activeRange: ClosedRange<Date> {
        period.dateRange(customStart: customStart, customEnd: customEnd)
    }

    private var matchingCount: Int {
        transactions.filter { activeRange.contains($0.date) }.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Periode Laporan") {
                    Picker("Periode", selection: $period) {
                        ForEach(ExportPeriod.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .onChange(of: period) { _, _ in generatedURL = nil }

                    if period == .custom {
                        DatePicker("Dari", selection: $customStart, displayedComponents: .date)
                            .onChange(of: customStart) { _, _ in generatedURL = nil }
                        DatePicker("Sampai", selection: $customEnd, displayedComponents: .date)
                            .onChange(of: customEnd) { _, _ in generatedURL = nil }
                    }

                    LabeledContent("Transaksi Termasuk", value: "\(matchingCount)")
                }

                Section {
                    Picker("Pemisah Kolom", selection: $delimiter) {
                        ForEach(CSVDelimiter.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .onChange(of: delimiter) { _, _ in generatedURL = nil }
                } header: {
                    Text("Format File")
                } footer: {
                    Text("CSV menggunakan encoding UTF-8 dengan BOM berisi 3 bagian: Ringkasan Eksekutif, Rekap per Kategori, dan Rincian Transaksi Lengkap.")
                }

                Section {
                    Button {
                        generateFile()
                    } label: {
                        Label("Buat File CSV", systemImage: "doc.badge.gearshape")
                            .font(.body.weight(.semibold))
                    }
                    .disabled(matchingCount == 0)

                    if let url = generatedURL {
                        ShareLink(item: url) {
                            Label("Bagikan / Simpan CSV", systemImage: "square.and.arrow.up")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(KepingTheme.accent)
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(KepingTheme.expense)
                    }
                }
            }
            .navigationTitle("Export CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }

    private func generateFile() {
        errorMessage = nil
        do {
            generatedURL = try ExportCSVService.generateCSVFile(
                transactions: transactions,
                range: activeRange,
                delimiter: delimiter
            )
            HapticManager.notify(.success)
        } catch {
            errorMessage = "Gagal membuat CSV: \(error.localizedDescription)"
            HapticManager.notify(.error)
        }
    }
}
