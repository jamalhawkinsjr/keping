import Foundation

enum CurrencyFormatter {
    private static let idrFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.decimalSeparator = ","
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        return formatter
    }()

    static func format(_ amount: Double, showSign: Bool = false) -> String {
        let rounded = amount.rounded()
        let absValue = abs(rounded)
        let formattedNumber = idrFormatter.string(from: NSNumber(value: absValue)) ?? "0"

        if rounded < 0 {
            return "-Rp \(formattedNumber)"
        }
        if showSign && rounded > 0 {
            return "+Rp \(formattedNumber)"
        }
        return "Rp \(formattedNumber)"
    }

    static func formatDigitsOnly(_ amount: Double) -> String {
        let absValue = abs(amount.rounded())
        return idrFormatter.string(from: NSNumber(value: absValue)) ?? "0"
    }

    static func compact(_ amount: Double) -> String {
        let sign = amount < 0 ? "-" : ""
        let absValue = abs(amount)
        switch absValue {
        case 1_000_000_000...:
            return String(format: "%@Rp %.1fM", sign, absValue / 1_000_000_000)
        case 1_000_000...:
            return String(format: "%@Rp %.1fjt", sign, absValue / 1_000_000)
        case 1_000...:
            return String(format: "%@Rp %.0frb", sign, absValue / 1_000)
        default:
            return format(amount)
        }
    }

    static func parseIDR(_ raw: String) -> Double? {
        var normalized = raw
            .replacingOccurrences(of: "Rp", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "IDR", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if normalized.hasSuffix(",-") || normalized.hasSuffix(".-") {
            normalized.removeLast(2)
        }

        guard !normalized.isEmpty else { return nil }

        // Distinguish trailing decimal (1-2 digits after last '.' or ',') from 3-digit thousand groups
        if let lastSepIndex = normalized.lastIndex(where: { $0 == "," || $0 == "." }) {
            let afterSep = normalized[normalized.index(after: lastSepIndex)...]
            if (1...2).contains(afterSep.count) && afterSep.allSatisfy(\.isNumber) {
                normalized = String(normalized[..<lastSepIndex])
            }
        }

        let digits = normalized.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        return Double(digits)
    }
}
