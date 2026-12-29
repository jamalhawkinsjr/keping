import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = SettingsViewModel()
    @State private var showingExportPDF = false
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

                    NavigationLink {
                        ReceivablesListView()
                    } label: {
                        Label("Talangan & Split Bill", systemImage: "person.2")
                    }
                }

                Section("Laporan & Backup Data") {
                    Button {
                        showingExportPDF = true
                    } label: {
                        Label("Export Laporan Keuangan (PDF)", systemImage: "doc.richtext")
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
                    HStack(spacing: 12) {
                        Image("KepingLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("keping")
                                .font(.body.weight(.semibold))
                            Text("Pencatat Keuangan Pribadi (IDR · Offline)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pengaturan")
            .sheet(isPresented: $showingExportPDF) {
                ExportPDFSheet()
            }
            .fileImporter(
                isPresented: $showingRestoreImporter,
                allowedContentTypes: [.json, .plainText, .text, .data],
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
