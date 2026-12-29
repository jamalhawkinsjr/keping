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
        let cleaned = raw
            .replacingOccurrences(of: "Rp", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "IDR", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty else { return nil }

        // Handle Indonesian format (1.500.000,00) vs decimal dot (1500000.00)
        var normalized = cleaned.replacingOccurrences(of: " ", with: "")
        if let commaRange = normalized.range(of: ",", options: .backwards) {
            let decimals = normalized[commaRange.upperBound...]
            if decimals.count <= 2 && decimals.allSatisfy(\.isNumber) {
                normalized = String(normalized[..<commaRange.lowerBound])
            }
        } else if let dotRange = normalized.range(of: ".", options: .backwards) {
            let decimals = normalized[dotRange.upperBound...]
            if decimals.count == 2 && decimals.allSatisfy(\.isNumber) {
                normalized = String(normalized[..<dotRange.lowerBound])
            }
        }

        let digits = normalized.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        return Double(digits)
    }
}
