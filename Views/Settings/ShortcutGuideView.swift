import SwiftUI

struct ShortcutGuideView: View {
    var body: some View {
        List {
            Section {
                stepRow(
                    number: "1",
                    title: "Buka aplikasi Shortcuts (Pintasan)",
                    detail: "Ketuk tombol + di pojok kanan atas untuk membuat shortcut baru."
                )
                stepRow(
                    number: "2",
                    title: "Tambahkan aksi Take Screenshot",
                    detail: "Cari dan pilih aksi 'Take Screenshot' (Ambil Tangkapan Layar)."
                )
                stepRow(
                    number: "3",
                    title: "Hubungkan ke Keping",
                    detail: "Tambahkan aksi kedua, cari 'Keping', lalu pilih 'Catat Screenshot Transaksi'. Pastikan inputnya terhubung ke hasil Screenshot."
                )
                stepRow(
                    number: "4",
                    title: "Pasang ke Back Tap atau Action Button",
                    detail: "Buka Settings iPhone > Accessibility > Touch > Back Tap (atau Settings > Action Button), lalu pilih shortcut yang baru Anda buat."
                )
            } header: {
                Text("Otomasi Screenshot Transaksi")
            } footer: {
                Text("Saat Anda selesai transfer atau belanja, cukup tekan Action Button atau ketuk belakang iPhone. Keping akan membaca nominal secara offline dan langsung membuka layar Review & Simpan.")
            }

            Section("Widget & Control Center") {
                LabeledContent("Home & Lock Screen", value: "Aksi Cepat Keping")
                LabeledContent("Control Center (iOS 18)", value: "Scan Struk Keping")
            }

            Section("Deep Link") {
                LabeledContent("Scan Struk", value: "financetracker://scan-screenshot")
                LabeledContent("Input Manual", value: "financetracker://add-transaction")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Panduan Shortcut")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(KepingTheme.accent, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
