import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = SettingsViewModel()
    @State private var showingExportCSV = false
    @State private var showingRestoreImporter = false

    var body: some View {
        NavigationStack {
            List {
                Section("Manajemen") {
                    NavigationLink {
                        CategoryManagerView()
                    } label: {
                        Label("Kategori & Anggaran Bulanan", systemImage: "square.grid.2x2")
                    }

                    NavigationLink {
                        RecurringListView()
                    } label: {
                        Label("Transaksi Berulang", systemImage: "repeat")
                    }
                }

                Section("Export & Backup Data") {
                    Button {
                        showingExportCSV = true
                    } label: {
                        Label("Export Laporan CSV (Sheets / Excel)", systemImage: "tablecells")
                    }

                    Button {
                        viewModel.createJSONBackup(context: modelContext)
                    } label: {
                        Label("Buat Backup Database JSON", systemImage: "externaldrive.badge.plus")
                    }
                    .disabled(viewModel.isProcessing)

                    if let backupURL = viewModel.exportedBackupURL {
                        ShareLink(item: backupURL) {
                            Label("Simpan / Bagikan File Backup JSON", systemImage: "square.and.arrow.up")
                                .foregroundStyle(KepingTheme.accent)
                        }
                    }

                    Button {
                        showingRestoreImporter = true
                    } label: {
                        Label("Restore Backup JSON dari Files", systemImage: "arrow.clockwise.icloud")
                    }
                    .disabled(viewModel.isProcessing)
                }

                if let status = viewModel.statusMessage {
                    Section {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(KepingTheme.income)
                    }
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(KepingTheme.expense)
                    }
                }

                Section("Otomasi iOS") {
                    NavigationLink {
                        ShortcutGuideView()
                    } label: {
                        Label("Panduan Setup Shortcut & Widget", systemImage: "command")
                    }
                }

                Section("Tentang") {
                    LabeledContent("Aplikasi", value: "keping")
                    LabeledContent("Mata Uang", value: "Rupiah (IDR)")
                    LabeledContent("Penyimpanan", value: "Lokal (SwiftData Offline)")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pengaturan")
            .sheet(isPresented: $showingExportCSV) {
                ExportCSVSheet()
            }
            .fileImporter(
                isPresented: $showingRestoreImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        viewModel.restoreJSONBackup(from: url, context: modelContext)
                    }
                case .failure(let error):
                    viewModel.errorMessage = "Gagal membuka file: \(error.localizedDescription)"
                }
            }
        }
    }
}
