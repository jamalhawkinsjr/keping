import AppIntents
import UIKit

struct LogScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "Catat Screenshot Transaksi"
    static var description = IntentDescription("Membaca screenshot struk atau bukti transfer secara offline lalu membuka layar Review & Simpan di Keping.")
    static var openAppWhenRun: Bool = true

    @Parameter(
        title: "Screenshot Transaksi",
        description: "Gambar hasil Take Screenshot atau foto struk.",
        supportedTypeIdentifiers: ["public.image"]
    )
    var screenshot: IntentFile?

    @MainActor
    func perform() async throws -> some IntentResult {
        if let file = screenshot, let image = UIImage(data: file.data) {
            let savedFilename = ReceiptImageStore.saveData(file.data)
            let parsed = try? await ReceiptParserService.shared.parse(image: image)

            let payload = PendingScanPayload(
                amount: parsed?.amount,
                date: parsed?.date,
                merchant: parsed?.merchant ?? "",
                transactionTypeRaw: (parsed?.transactionType ?? .expense).rawValue,
                receiptFilename: savedFilename,
                suggestedWalletHint: parsed?.suggestedWalletHint,
                suggestedCategoryHint: parsed?.suggestedCategoryHint,
                adminFee: parsed?.adminFee
            )
            PendingScanStore.save(payload)
        } else {
            PendingScanStore.markOpenScanner()
        }

        NotificationCenter.default.post(name: .kepingDidReceivePendingScan, object: nil)
        return .result()
    }
}
