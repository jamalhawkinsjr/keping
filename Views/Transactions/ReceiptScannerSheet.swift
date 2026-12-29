import PhotosUI
import SwiftUI
import UIKit

struct ReceiptScannerSheet: View {
    @Environment(\.dismiss) private var dismiss

    enum ScanDestination: String, CaseIterable, Identifiable {
        case transaction = "Catat Transaksi"
        case splitBill = "Split Bill"

        var id: String { rawValue }
    }

    let onParsedForTransaction: (ParsedReceiptData) -> Void
    let onParsedForSplitBill: (ParsedReceiptData) -> Void

    @State private var destination: ScanDestination = .transaction
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var isProcessing = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Picker("Tujuan Hasil Scan", selection: $destination) {
                    ForEach(ScanDestination.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 24)
                .padding(.top, 12)

                Spacer()

                if isProcessing {
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                        Text("Membaca teks struk secara lokal...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: destination == .splitBill ? "person.2.crop.square.stack" : "doc.viewfinder")
                            .font(.system(size: 48))
                            .foregroundStyle(KepingTheme.accent)

                        Text(destination == .splitBill ? "Scan Struk untuk Split Bill" : "Scan Struk atau Screenshot")
                            .font(.title3.weight(.semibold))

                        Text(
                            destination == .splitBill
                                ? "Daftar item, pajak, dan service charge akan dibaca secara offline untuk dibagi bersama teman."
                                : "Nominal, tanggal, dompet, dan kategori akan dibaca otomatis secara offline dengan Apple Vision."
                        )
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(KepingTheme.expense)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    VStack(spacing: 12) {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                errorMessage = nil
                                showingCamera = true
                            } label: {
                                Label("Ambil Foto dengan Kamera", systemImage: "camera")
                                    .font(.body.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(KepingTheme.accent)
                        }

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Pilih dari Galeri / Screenshot", systemImage: "photo.on.rectangle")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 24)
                }

                Spacer()
            }
            .navigationTitle("Scan Struk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await processPhotoItem(newItem)
                }
            }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraPickerView { image in
                    Task {
                        await processImage(image)
                    }
                }
                .ignoresSafeArea()
            }
        }
    }

    @MainActor
    private func processPhotoItem(_ item: PhotosPickerItem) async {
        isProcessing = true
        errorMessage = nil
        defer { isProcessing = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            errorMessage = "Gambar gagal dimuat dari galeri."
            HapticManager.notify(.error)
            return
        }

        await runOCR(on: image, rawData: data)
    }

    @MainActor
    private func processImage(_ image: UIImage) async {
        isProcessing = true
        errorMessage = nil
        defer { isProcessing = false }

        let data = image.jpegData(compressionQuality: 0.85)
        await runOCR(on: image, rawData: data)
    }

    @MainActor
    private func runOCR(on image: UIImage, rawData: Data?) async {
        let filename: String?
        if let rawData {
            filename = ReceiptImageStore.saveData(rawData)
        } else {
            filename = ReceiptImageStore.save(image)
        }

        do {
            var parsed = try await ReceiptParserService.shared.parse(image: image)
            parsed.receiptFilename = filename
            switch destination {
            case .transaction:
                onParsedForTransaction(parsed)
            case .splitBill:
                onParsedForSplitBill(parsed)
            }
        } catch {
            errorMessage = error.localizedDescription
            HapticManager.notify(.error)
        }
    }
}

private struct CameraPickerView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImagePicked: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPickerView

        init(_ parent: CameraPickerView) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
