import PDFKit
import SwiftData
import SwiftUI

struct ExportPDFSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var period: ExportPeriod = .monthly
    @State private var customStart: Date = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
    @State private var customEnd: Date = .now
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
                    Button {
                        generatePDF()
                    } label: {
                        Label("Buat Laporan PDF", systemImage: "doc.richtext")
                            .font(.body.weight(.semibold))
                    }
                    .disabled(matchingCount == 0)

                    if let url = generatedURL {
                        ShareLink(item: url) {
                            Label("Simpan / Bagikan PDF", systemImage: "square.and.arrow.up")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(KepingTheme.accent)
                        }
                    }
                } footer: {
                    Text("Laporan A4 berisi logo Keping, Ringkasan Eksekutif, Rekap per Kategori, dan Rincian Transaksi Lengkap.")
                }

                if let url = generatedURL {
                    Section("Pratinjau PDF") {
                        PDFPreviewView(url: url)
                            .frame(height: 420)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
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
            .navigationTitle("Export Laporan PDF")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }

    private func generatePDF() {
        errorMessage = nil
        do {
            generatedURL = try ExportPDFService.generatePDFReport(
                transactions: transactions,
                range: activeRange
            )
            HapticManager.notify(.success)
        } catch {
            errorMessage = "Gagal membuat laporan PDF: \(error.localizedDescription)"
            HapticManager.notify(.error)
        }
    }
}

private struct PDFPreviewView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}
