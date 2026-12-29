import Foundation
import Observation

enum AppTab: Hashable {
    case dashboard
    case transactions
    case analytics
    case settings
}

enum ActiveModal: Identifiable {
    case addTransaction(prefill: ParsedReceiptData?)
    case scanReceipt

    var id: String {
        switch self {
        case .addTransaction(let prefill):
            return "add-\(prefill?.receiptFilename ?? "manual")"
        case .scanReceipt:
            return "scan-receipt"
        }
    }
}

@Observable
final class AppNavigationViewModel {
    var selectedTab: AppTab = .dashboard
    var activeModal: ActiveModal?
    private var queuedReview: ParsedReceiptData?

    func openManualEntry() {
        HapticManager.impact(.light)
        activeModal = .addTransaction(prefill: nil)
    }

    func openScanner() {
        HapticManager.impact(.light)
        activeModal = .scanReceipt
    }

    func openReview(with parsed: ParsedReceiptData) {
        HapticManager.notify(.success)
        if activeModal != nil {
            queuedReview = parsed
            activeModal = nil
        } else {
            activeModal = .addTransaction(prefill: parsed)
        }
    }

    func handleSheetDismissed() {
        if let queued = queuedReview {
            queuedReview = nil
            activeModal = .addTransaction(prefill: queued)
        }
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "financetracker" else { return }
        let host = url.host?.lowercased() ?? ""
        switch host {
        case "scan-screenshot":
            openScanner()
        case "add-transaction":
            openManualEntry()
        default:
            break
        }
    }

    func consumePendingScanIfNeeded() {
        if let payload = PendingScanStore.consumePayload() {
            let parsed = ParsedReceiptData(
                amount: payload.amount,
                date: payload.date,
                merchant: payload.merchant,
                transactionType: TransactionType(rawValue: payload.transactionTypeRaw) ?? .expense,
                rawText: "",
                receiptFilename: payload.receiptFilename
            )
            openReview(with: parsed)
        } else if PendingScanStore.consumeOpenScanner() {
            openScanner()
        }
    }
}
