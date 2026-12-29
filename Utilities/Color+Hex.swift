import SwiftUI

enum KepingTheme {
    static let accent = Color(hex: "#0F766E")
    static let income = Color(hex: "#15803D")
    static let expense = Color(hex: "#DC2626")
    static let warning = Color(hex: "#D97706")
    static let transfer = Color(hex: "#2563EB")

    static let presetHexColors: [String] = [
        "#0F766E",
        "#1D4ED8",
        "#B45309",
        "#BE123C",
        "#4338CA",
        "#15803D",
        "#334155",
        "#0369A1"
    ]
}

extension Color {
    init(hex: String) {
        let sanitized = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&rgb)

        let r, g, b: Double
        if sanitized.count == 6 {
            r = Double((rgb & 0xFF0000) >> 16) / 255.0
            g = Double((rgb & 0x00FF00) >> 8) / 255.0
            b = Double(rgb & 0x0000FF) / 255.0
        } else {
            r = 0.06
            g = 0.46
            b = 0.43
        }
        self.init(red: r, green: g, blue: b)
    }
}
