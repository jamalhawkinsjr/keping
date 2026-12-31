<p align="left">
  <img src="docs/logo.png" alt="Logo Keping" width="76" />
</p>

# keping

Aplikasi pencatat keuangan pribadi native iOS untuk pengguna Indonesia. Dibangun penuh menggunakan framework native Apple (**SwiftUI**, **SwiftData**, **Swift Charts**, **Apple Vision**, **AppIntents**, **PDFKit**, dan **WidgetKit**), berjalan 100% offline tanpa library eksternal, dan terkunci pada format **Rupiah (IDR)**.

[![iOS Build & Test](https://github.com/jamalhawkinsjr/keping/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/jamalhawkinsjr/keping/actions/workflows/ios-ci.yml)

---

## Tangkapan Layar

| Dashboard | Transaksi | Analitik |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01-dashboard.png" alt="Dashboard Keping" width="240" /> | <img src="docs/screenshots/02-transaksi.png" alt="Daftar Transaksi Keping" width="240" /> | <img src="docs/screenshots/03-analitik.png" alt="Analitik dan Grafik Keping" width="240" /> |

| Pengaturan | Split Bill & Talangan |
| :---: | :---: |
| <img src="docs/screenshots/04-pengaturan.png" alt="Pengaturan Keping" width="240" /> | <img src="docs/screenshots/05-split-bill.png" alt="Split Bill dan Talangan Keping" width="240" /> |

---

## Fitur Utama

### 1. Dompet, Investasi, Edit Saldo & Kartu Kredit
- Kelola banyak dompet sekaligus: **Tunai**, **Rekening Bank**, **E-Wallet**, **Tabungan**, **Investasi**, dan **Kartu Kredit** dengan SF Symbols, warna, saldo awal, serta opsi *Kecualikan dari Total Net Worth*.
- **Dompet Investasi & Grafik Nilai:** Hitung otomatis **keuntungan atau kerugian (`Rp` dan `%`)** dari saldo awal lengkap dengan grafik perkembangan nilai (**Swift Charts**) setiap kali Anda memperbarui saldo.
- **Siklus Kartu Kredit:** Catat **Limit Kredit** dengan indikator rasio pemakaian, **Tanggal Cetak Tagihan**, **Tanggal Jatuh Tempo**, pengingat notifikasi lokal otomatis pada **H-3** dan **Hari H**, serta tombol **Bayar Tagihan** (transfer dari rekening ke kartu kredit).
- **Edit Saldo:** Masukkan saldo aktual terbaru dari halaman detail dompet; Keping menghitung selisihnya, mencatat penyesuaian otomatis tanpa merusak riwayat sebelumnya, dan merekam titik grafik perkembangan saldo.

### 2. Pencatatan Transaksi, Biaya Admin Transfer & Jadwal Berulang
- **3 Tipe Transaksi:** Pemasukan (*Income*), Pengeluaran (*Expense*), dan **Transfer antar dompet** (tidak dihitung sebagai pemasukan/pengeluaran di analitik).
- **Biaya Admin pada Transfer:** Kolom opsional biaya admin (misalnya Rp 2.500 BI-FAST atau Rp 6.500) otomatis terpotong dari dompet asal sementara dompet tujuan menerima nominal transfer utuh.
- **Transaksi Berulang:** Mendukung jadwal harian, mingguan, bulanan, atau tahunan yang otomatis tercatat saat jatuh tempo ketika aplikasi dibuka.
- Edit, duplikasi (geser kanan), dan hapus transaksi (geser kiri) dengan pembaruan saldo otomatis serta lampiran foto struk lokal.

### 3. Smart Scan Struk & Screenshot (Offline OCR)
- Ambil foto dari **Kamera** atau pilih dari **Galeri (`PhotosPicker`)**.
- Menggunakan **Apple Vision (`VNRecognizeTextRequest`)** dengan `recognitionLevel = .accurate`, pelurusan otomatis untuk struk miring (`deskew` berbasis sudut teks & rasio aspek), rekonstruksi baris multi-kolom berbasis koordinat, serta dukungan orientasi EXIF kamera sepenuhnya di perangkat tanpa internet.
- **Format Struk Kompleks:** Mendukung struk kasir standar, restoran 3 kolom (`Qty | Item | Harga Satuan | Total`), minimarket 2 baris per item, serta screenshot pesan-antar online (**GoFood / GrabFood / ShopeeFood**) termasuk ongkos kirim, biaya layanan, dan diskon/promo.
- **Auto-Deteksi Lengkap:** `ReceiptParserService` mengekstrak nominal total (membedakan desimal akhir seperti `100.000,00`, `100,000.00`, dan `100.000,-` dari pemisah ribuan `100.000` / `100,000`), biaya transfer (`Biaya Transfer`, `Biaya Admin`, `BI-FAST`), tanggal & jam Indonesia, nama merchant/pengirim, tipe transaksi, hingga **auto-pilih dompet** (`BCA`, `Mandiri`, `BRI`, `BNI`, `GoPay`, `OVO`, `DANA`, `ShopeePay`, `QRIS`) dan **auto-pilih kategori** (`Indomaret`, `Alfamart`, `Grab`, `Gojek`, `PLN`, dan lainnya).

### 4. Split Bill & Talangan (Piutang)
- Scan struk makan bareng langsung dari tombol **Kamera / Pilih Struk** di dalam layar **Split Bill & Talangan** (daftar item, pajak PB1/PPN, *service charge* / ongkir, dan diskon/promo otomatis dibaca dari struk) atau input secara manual.
- **Fleksibel & Mudah Dikoreksi:** Ketuk nama peserta pada tiap item untuk membagi porsi bersama, gunakan tombol **Pecah Nx** untuk memecah item multi-jumlah menjadi satuan, atau ketuk nama/harga item untuk langsung mengubahnya.
- **Proporsional & Terverifikasi:** Pajak, biaya layanan/ongkir, dan diskon/promo dibagi secara proporsional, dilengkapi indikator kecocokan antara total Split Bill dan total asli pada struk.
- Porsi Anda masuk sebagai **Pengeluaran**, sedangkan porsi teman dicatat sebagai **Talangan / Piutang** yang tampil di Dashboard.
- Saat teman melunasi, ketuk **Lunas** dan pilih dompet penerima: saldo bertambah otomatis tanpa mengubah statistik pemasukan atau pengeluaran bulanan.

### 5. Otomasi Shortcut (`AppIntents`), Deep Link & WidgetKit
- **`LogScreenshotIntent`:** Mendukung otomasi **Action Button** atau **Back Tap** (`Take Screenshot` -> `Catat Screenshot Transaksi`) yang langsung membaca screenshot secara offline dan membuka layar Review & Simpan.
- **Deep Link:** `financetracker://scan-screenshot` dan `financetracker://add-transaction`.
- **WidgetKit:** Widget Home Screen (ukuran **Small** & **Medium**, adaptif untuk mode **Full Color** maupun **Tinted/Clear iOS 18+**), Lock Screen, dan **Control Center Widget** (iOS 18+) untuk akses 1 ketukan.
- Panduan lengkap setup Shortcut tersedia langsung di tab **Pengaturan**.

### 6. Kategori Kustom, Anggaran Bulanan & Analitik
- Kategori default harian + tambah/edit kategori kustom dengan SF Symbols, warna, dan batas anggaran bulanan.
- **Anggaran Bulanan:** Progress bar warna semantik (Hijau `<75%`, Kuning `75-99%`, Merah `>=100%`), sisa dana, dan estimasi *daily safe spend*.
- **Analitik (Swift Charts):** Filter periode *Mingguan, Bulanan, Tahunan, Kustom* dengan Donut Chart komposisi kategori, Bar Chart tren arus kas, serta ringkasan Pemasukan, Pengeluaran, Net Cashflow, dan Savings Rate.

### 7. Export Laporan Keuangan PDF, Backup JSON, Tema & Bahasa
- **Export Laporan PDF (A4):** Laporan rapi multi-halaman lengkap dengan **logo Keping**, pratinjau langsung (`PDFKit`), dan tombol bagikan (`ShareLink`), tersusun atas:
  1. **Ringkasan Eksekutif** (Pemasukan, Pengeluaran, Arus Kas Bersih, Savings Rate)
  2. **Rekap per Kategori** dengan proporsi persentase
  3. **Rincian Transaksi Lengkap** dengan tabel yang otomatis berlanjut antar halaman
- **Backup & Restore JSON Lokal:** Export seluruh database SwiftData (dompet, kategori, transaksi, jadwal berulang, talangan, dan riwayat nilai investasi) ke satu file `.json` melalui *Files* iOS dan pulihkan kapan saja.
- **Tema & Bahasa:** Pilihan tema **Sistem / Terang / Gelap** dan bahasa **Bahasa Indonesia / English** langsung di tab **Pengaturan**.

---

## Tech Stack & Arsitektur

- **Minimum OS:** iOS 17.0+ (mendukung Control Center Widget di iOS 18.0+)
- **UI & Navigasi:** SwiftUI (Tema Sistem/Terang/Gelap, Bahasa Indonesia & English)
- **Database Lokal:** SwiftData
- **Grafik:** Swift Charts
- **OCR:** Apple Vision
- **Laporan PDF:** `UIGraphicsPDFRenderer` & `PDFKit`
- **Otomasi & Widget:** AppIntents & WidgetKit
- **Arsitektur:** MVVM (`Models`, `Views`, `ViewModels`, `Components`, `Utilities`, `Services`, `Intents`, `Widgets`)
- **Dependensi Eksternal:** Tidak ada (100% native Apple frameworks)

---

## Unduh & Instalasi

### Opsi 1: Unduh `.ipa` dari GitHub Releases
1. Unduh file `.ipa` terbaru dari halaman [Releases](https://github.com/jamalhawkinsjr/keping/releases/latest).
2. Karena file `.ipa` dibangun tanpa sertifikat distribusi Apple berbayar (unsigned), pasang menggunakan salah satu alat sideloading berikut:
   - **AltStore** / **SideStore** / **Sideloadly** (dengan Apple ID pribadi)
   - **TrollStore** (pada perangkat yang mendukung)

### Opsi 2: Build dari Source di Xcode (macOS)
```bash
git clone https://github.com/jamalhawkinsjr/keping.git
cd keping
brew install xcodegen
xcodegen generate
open Keping.xcodeproj
```
1. Pilih target **Keping** dan atur **Signing & Capabilities** dengan Apple ID / Team Anda.
2. Untuk berbagi state Widget Extension lintas proses di perangkat nyata, aktifkan capability **App Groups** (`group.com.keping.shared`) pada target `Keping` dan `KepingWidgets`.
3. Jalankan pada iPhone Simulator atau perangkat iOS Anda (`Cmd + R`).

### Izin `Info.plist`
Sudah dikonfigurasi di `Info.plist`:
- `NSCameraUsageDescription` (foto struk belanja)
- `NSPhotoLibraryUsageDescription` (pilih foto struk/screenshot dari galeri)
- `NSUserNotificationsUsageDescription` (pengingat jatuh tempo kartu kredit)

---

## Kredit
Dikembangkan oleh **jamalhawkins**.
