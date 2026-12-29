import Foundation
import Observation
import SwiftData

@Observable
final class SettingsViewModel {
    var exportedBackupURL: URL?
    var statusMessage: String?
    var errorMessage: String?
    var isProcessing: Bool = false

    func createJSONBackup(context: ModelContext) {
        isProcessing = true
        errorMessage = nil
        statusMessage = nil
        defer { isProcessing = false }

        do {
            let url = try BackupJSONService.exportBackup(from: context)
            exportedBackupURL = url
            statusMessage = "File backup JSON siap dibagikan atau disimpan ke Files."
            HapticManager.notify(.success)
        } catch {
            errorMessage = "Gagal membuat backup: \(error.localizedDescription)"
            HapticManager.notify(.error)
        }
    }

    func restoreJSONBackup(from url: URL, context: ModelContext) {
        isProcessing = true
        errorMessage = nil
        statusMessage = nil
        defer { isProcessing = false }

        do {
            let restored = try BackupJSONService.restoreBackup(from: url, into: context)
            statusMessage = "Restore berhasil: \(restored.wallets) dompet dan \(restored.transactions) transaksi dipulihkan."
            HapticManager.notify(.success)
        } catch {
            errorMessage = "Gagal memulihkan backup: \(error.localizedDescription)"
            HapticManager.notify(.error)
        }
    }
}
