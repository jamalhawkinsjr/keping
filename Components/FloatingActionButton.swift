import SwiftUI

struct FloatingActionButton: View {
    let onManualEntry: () -> Void
    let onScanReceipt: () -> Void
    let onSplitBill: () -> Void

    var body: some View {
        Menu {
            Button(action: onManualEntry) {
                Label("Input Manual", systemImage: "square.and.pencil")
            }

            Button(action: onScanReceipt) {
                Label("Scan Struk / Screenshot", systemImage: "doc.viewfinder")
            }

            Button(action: onSplitBill) {
                Label("Split Bill / Talangan", systemImage: "person.2")
            }
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(KepingTheme.accent, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        }
        .accessibilityLabel("Tambah Transaksi")
        .accessibilityHint("Buka pilihan input manual, scan struk, atau split bill")
    }
}
