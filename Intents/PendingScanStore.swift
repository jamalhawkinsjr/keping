import Foundation

struct PendingScanPayload: Codable, Equatable {
    var amount: Double?
    var date: Date?
    var merchant: String
    var transactionTypeRaw: String
    var receiptFilename: String?
    var suggestedWalletHint: String? = nil
    var suggestedCategoryHint: String? = nil
    var adminFee: Double? = nil
}

extension Notification.Name {
    static let kepingDidReceivePendingScan = Notification.Name("keping.didReceivePendingScan")
}

enum PendingScanStore {
    static let appGroupID = "group.com.keping.shared"
    private static let payloadKey = "keping.pendingScanPayload"
    private static let openScannerKey = "keping.pendingOpenScanner"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static func save(_ payload: PendingScanPayload) {
        if let encoded = try? JSONEncoder().encode(payload) {
            defaults.set(encoded, forKey: payloadKey)
            defaults.set(false, forKey: openScannerKey)
        }
    }

    static func consumePayload() -> PendingScanPayload? {
        guard let data = defaults.data(forKey: payloadKey),
              let payload = try? JSONDecoder().decode(PendingScanPayload.self, from: data) else {
            return nil
        }
        defaults.removeObject(forKey: payloadKey)
        return payload
    }

    static func markOpenScanner() {
        defaults.set(true, forKey: openScannerKey)
    }

    static func consumeOpenScanner() -> Bool {
        let shouldOpen = defaults.bool(forKey: openScannerKey)
        if shouldOpen {
            defaults.set(false, forKey: openScannerKey)
        }
        return shouldOpen
    }
}
