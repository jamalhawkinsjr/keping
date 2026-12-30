import SwiftUI

enum AppThemePreference: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    func label(for language: AppLanguagePreference) -> String {
        switch (self, language) {
        case (.system, .indonesian): return "Sistem"
        case (.light, .indonesian): return "Terang"
        case (.dark, .indonesian): return "Gelap"
        case (.system, .english): return "System"
        case (.light, .english): return "Light"
        case (.dark, .english): return "Dark"
        }
    }
}

enum AppLanguagePreference: String, CaseIterable, Identifiable {
    case indonesian = "id"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .indonesian: return "Bahasa Indonesia"
        case .english: return "English"
        }
    }

    var locale: Locale {
        switch self {
        case .indonesian: return Locale(identifier: "id_ID")
        case .english: return Locale(identifier: "en_US")
        }
    }
}

enum AppPreferenceKeys {
    static let theme = "keping.theme"
    static let language = "keping.language"
}

enum L10n {
    static func t(_ indonesian: String, _ english: String, languageRaw: String) -> String {
        languageRaw == AppLanguagePreference.english.rawValue ? english : indonesian
    }
}
