import SwiftUI

struct FloatingActionButton: View {
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue

    let onManualEntry: () -> Void
    let onScanReceipt: () -> Void
    let onSplitBill: () -> Void

    private func t(_ id: String, _ en: String) -> String {
        L10n.t(id, en, languageRaw: languageRaw)
    }

    var body: some View {
        Menu {
            Button(action: onManualEntry) {
                Label(t("Input Manual", "Manual Entry"), systemImage: "square.and.pencil")
            }

            Button(action: onScanReceipt) {
                Label(t("Scan Struk / Screenshot", "Scan Receipt / Screenshot"), systemImage: "doc.viewfinder")
            }

            Button(action: onSplitBill) {
                Label(t("Split Bill / Talangan", "Split Bill / Advances"), systemImage: "person.2")
            }
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(KepingTheme.accent, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        }
        .accessibilityLabel(t("Tambah Transaksi", "Add Transaction"))
        .accessibilityHint(t("Buka pilihan input manual, scan struk, atau split bill", "Open manual entry, receipt scan, or split bill"))
    }
}
