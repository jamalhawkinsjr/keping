import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferenceKeys.theme) private var themeRaw: String = AppThemePreference.system.rawValue
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue

    @State private var viewModel = SettingsViewModel()
    @State private var showingExportPDF = false
    @State private var showingRestoreImporter = false

    private var currentLanguage: AppLanguagePreference {
        AppLanguagePreference(rawValue: languageRaw) ?? .indonesian
    }

    private func t(_ id: String, _ en: String) -> String {
        L10n.t(id, en, languageRaw: languageRaw)
    }

    var body: some View {
        NavigationStack {
            List {
                Section(t("Tampilan & Bahasa", "Appearance & Language")) {
                    Picker(selection: $themeRaw) {
                        ForEach(AppThemePreference.allCases) { option in
                            Text(option.label(for: currentLanguage)).tag(option.rawValue)
                        }
                    } label: {
                        Label(t("Tema", "Theme"), systemImage: "circle.lefthalf.filled")
                    }

                    Picker(selection: $languageRaw) {
                        ForEach(AppLanguagePreference.allCases) { lang in
                            Text(lang.displayName).tag(lang.rawValue)
                        }
                    } label: {
                        Label(t("Bahasa", "Language"), systemImage: "globe")
                    }
                }

                Section(t("Manajemen", "Management")) {
                    NavigationLink {
                        CategoryManagerView()
                    } label: {
                        Label(t("Kategori & Anggaran Bulanan", "Categories & Monthly Budgets"), systemImage: "square.grid.2x2")
                    }

                    NavigationLink {
                        RecurringListView()
                    } label: {
                        Label(t("Transaksi Berulang", "Recurring Transactions"), systemImage: "repeat")
                    }

                    NavigationLink {
                        ReceivablesListView()
                    } label: {
                        Label(t("Talangan & Split Bill", "Split Bill & Advances"), systemImage: "person.2")
                    }
                }

                Section(t("Laporan & Backup Data", "Reports & Backup")) {
                    Button {
                        showingExportPDF = true
                    } label: {
                        Label(t("Export Laporan Keuangan (PDF)", "Export Financial Report (PDF)"), systemImage: "doc.richtext")
                    }

                    Button {
                        viewModel.createJSONBackup(context: modelContext)
                    } label: {
                        Label(t("Buat Backup Database JSON", "Create JSON Database Backup"), systemImage: "externaldrive.badge.plus")
                    }
                    .disabled(viewModel.isProcessing)

                    if let backupURL = viewModel.exportedBackupURL {
                        ShareLink(item: backupURL) {
                            Label(t("Simpan / Bagikan File Backup JSON", "Save / Share JSON Backup"), systemImage: "square.and.arrow.up")
                                .foregroundStyle(KepingTheme.accent)
                        }
                    }

                    Button {
                        showingRestoreImporter = true
                    } label: {
                        Label(t("Restore Backup JSON dari Files", "Restore JSON Backup from Files"), systemImage: "arrow.clockwise.icloud")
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

                Section(t("Otomasi iOS", "iOS Automation")) {
                    NavigationLink {
                        ShortcutGuideView()
                    } label: {
                        Label(t("Panduan Setup Shortcut & Widget", "Shortcut & Widget Setup Guide"), systemImage: "command")
                    }
                }

                Section(t("Tentang", "About")) {
                    HStack(spacing: 12) {
                        Image("KepingLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("keping")
                                .font(.body.weight(.semibold))
                            Text(t("Pencatat Keuangan Pribadi (IDR · Offline)", "Personal Finance Tracker (IDR · Offline)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)

                    LabeledContent(t("Pengembang", "Developer"), value: "jamalhawkins")
                    LabeledContent(
                        t("Versi", "Version"),
                        value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.1"
                    )
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(t("Pengaturan", "Settings"))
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
                    viewModel.errorMessage = t(
                        "Gagal membuka file: \(error.localizedDescription)",
                        "Failed to open file: \(error.localizedDescription)"
                    )
                }
            }
        }
    }
}
