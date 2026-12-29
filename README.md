<p align="left">
  <img src="docs/logo.png" alt="Logo Keping" width="76" />
</p>

# keping

Aplikasi pencatat keuangan pribadi native iOS untuk pengguna Indonesia. Dibangun penuh dengan framework native Apple (**SwiftUI**, **SwiftData**, **Swift Charts**, **Apple Vision**, **AppIntents**, **PDFKit**, dan **WidgetKit**), berjalan 100% offline tanpa library eksternal, dan terkunci pada format **Rupiah (IDR)**.

[![iOS Build & Test](https://github.com/jamalhawkinsjr/keping/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/jamalhawkinsjr/keping/actions/workflows/ios-ci.yml)

---

## Tangkapan Layar

| Dashboard | Transaksi | Analitik |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01-dashboard.png" alt="Dashboard Keping" width="240" /> | <img src="docs/screenshots/02-transaksi.png" alt="Daftar Transaksi Keping" width="240" /> | <img src="docs/screenshots/03-analitik.png" alt="Analitik dan Grafik Keping" width="240" /> |

| Pengaturan | Tambah Transaksi |
| :---: | :---: |
| <img src="docs/screenshots/04-pengaturan.png" alt="Pengaturan Keping" width="240" /> | <img src="docs/screenshots/05-tambah-transaksi.png" alt="Form Tambah Transaksi Keping" width="240" /> |

---

## Fitur Utama

### 1. Dompet, Rekonsiliasi Saldo & Kartu Kredit
- Mendukung banyak dompet sekaligus: **Tunai**, **Rekening Bank**, **E-Wallet**, **Tabungan**, dan **Kartu Kredit** lengkap dengan SF Symbols, warna, saldo awal, serta opsi *Kecualikan dari Total Net Worth*.
- **Siklus Kartu Kredit:** Pencatatan **Limit Kredit** dengan indikator rasio pemakaian, **Tanggal Cetak Tagihan**, **Tanggal Jatuh Tempo**, pengingat notifikasi lokal otomatis pada **H-3** dan **Hari H**, serta tombol **Bayar Tagihan** (mencatat transfer dari rekening ke kartu kredit).
- **Rekonsiliasi Saldo:** Masukkan saldo aktual rekening asli dari halaman detail dompet; Keping menghitung selisihnya dan mencatat transaksi penyesuaian otomatis tanpa merusak riwayat sebelumnya.

### 2. Pencatatan Transaksi & Transaksi Berulang
- **3 Tipe Transaksi:** Pemasukan (*Income*), Pengeluaran (*Expense*), dan **Transfer antar dompet** (tidak dihitung sebagai pemasukan/pengeluaran di analitik).
- Lengkap dengan nominal Rupiah (`Rp 1.500.000`), kategori, dompet asal/tujuan, tanggal & jam, catatan, serta lampiran foto struk lokal.
- **Transaksi Berulang:** Jadwal harian, mingguan, bulanan, atau tahunan yang otomatis terbuat saat jatuh tempo ketika aplikasi dibuka.
- Edit, duplikasi (geser kanan), dan hapus transaksi (geser kiri) dengan pembaruan saldo otomatis.

### 3. Smart Scan Struk & Screenshot (Offline OCR)
- Ambil foto langsung dari **Kamera** atau pilih dari **Galeri (`PhotosPicker`)**.
- Memakai **Apple Vision (`VNRecognizeTextRequest`)** dengan `recognitionLevel = .accurate` dan bahasa `id-ID` + `en-US` sepenuhnya secara lokal tanpa koneksi internet.
- `ReceiptParserService` mengekstrak kandidat **Nominal Total**, **Tanggal & Jam Indonesia**, **Nama Merchant/Tujuan**, serta **Tipe Transaksi**, lalu membuka layar **Review & Simpan** yang sudah terisi otomatis beserta lampiran gambarnya.

### 4. Otomasi Shortcut (`AppIntents`), Deep Link & WidgetKit
- **`LogScreenshotIntent`:** Mendukung otomasi **Action Button** atau **Back Tap** (`Take Screenshot` -> `Catat Screenshot Transaksi`) yang langsung membaca screenshot dan membuka layar Review & Simpan.
- **Deep Link:** `financetracker://scan-screenshot` dan `financetracker://add-transaction`.
- **WidgetKit:** Widget Home Screen, Lock Screen, dan **Control Center Widget** (iOS 18+) untuk akses 1 ketukan.
- Panduan lengkap setup Shortcut tersedia langsung di tab **Pengaturan**.

### 5. Kategori Kustom, Anggaran Bulanan & Analitik
- Kategori default harian + tambah/edit kategori kustom dengan SF Symbols, warna, dan batas anggaran bulanan.
- **Anggaran Bulanan:** Progress bar warna semantik (Hijau `<75%`, Kuning `75-99%`, Merah `>=100%`), sisa dana, dan estimasi *daily safe spend*.
- **Analitik (Swift Charts):** Filter periode *Mingguan, Bulanan, Tahunan, Rentang Kustom* dengan Donut Chart komposisi kategori, Bar Chart tren arus kas, serta ringkasan Pemasukan, Pengeluaran, Net Cashflow, dan Savings Rate.

### 6. Search, Filter, Export Laporan PDF & Backup JSON
- Pencarian catatan/kategori/dompet/nominal serta filter berdasarkan tipe, dompet, kategori, dan rentang tanggal.
- **Export Laporan Keuangan (PDF):** Laporan A4 multi-halaman berlogo Keping dengan pratinjau langsung (`PDFKit`) dan tombol bagikan (`ShareLink`), berisi **1) Ringkasan Eksekutif**, **2) Rekap per Kategori**, dan **3) Rincian Transaksi Lengkap** untuk periode *Mingguan, Bulanan, Tahunan,* atau *Rentang Kustom*.
- **Backup & Restore JSON Lokal:** Export seluruh database SwiftData ke satu file `.json` melalui *Files* iOS dan pulihkan kapan saja.

---

## Tech Stack & Arsitektur

- **Minimum OS:** iOS 17.0+ (mendukung Control Center Widget di iOS 18.0+)
- **UI & Navigasi:** SwiftUI (adaptif Light & Dark Mode)
- **Database Lokal:** SwiftData
- **Grafik:** Swift Charts
- **OCR:** Apple Vision
- **Otomasi & Widget:** AppIntents & WidgetKit
- **Arsitektur:** MVVM (`Models`, `Views`, `ViewModels`, `Components`, `Utilities`, `Services`, `Intents`, `Widgets`)
- **Dependensi Eksternal:** Tidak ada (100% native Apple frameworks)

---

## Unduh & Instalasi

### Opsi 1: Unduh `.ipa` dari GitHub Releases
1. Unduh file **`Keping-v1.0.0-unsigned.ipa`** dari halaman [Releases](https://github.com/jamalhawkinsjr/keping/releases/latest).
2. Karena file `.ipa` dibangun tanpa sertifikat distribusi berbayar (unsigned), pasang menggunakan salah satu alat sideloading berikut:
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
