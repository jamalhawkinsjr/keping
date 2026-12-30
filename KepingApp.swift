import SwiftData
import SwiftUI

@main
struct KepingApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppPreferenceKeys.theme) private var themeRaw: String = AppThemePreference.system.rawValue
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue
    @State private var navigation = AppNavigationViewModel()

    private static let isUITestDemo = CommandLine.arguments.contains("-UITestSeedDemoData")

    private var themePreference: AppThemePreference {
        AppThemePreference(rawValue: themeRaw) ?? .system
    }

    private var languagePreference: AppLanguagePreference {
        AppLanguagePreference(rawValue: languageRaw) ?? .indonesian
    }

    private let modelContainer: ModelContainer = {
        let schema = Schema([
            Wallet.self,
            Category.self,
            Transaction.self,
            RecurringTransaction.self,
            SplitReceivable.self,
            WalletValueSnapshot.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: isUITestDemo)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Gagal menginisialisasi SwiftData ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView(navigation: navigation)
                .tint(KepingTheme.accent)
                .preferredColorScheme(themePreference.colorScheme)
                .environment(\.locale, languagePreference.locale)
                .onAppear {
                    let context = modelContainer.mainContext
                    DefaultDataSeeder.seedIfNeeded(context: context)
                    if Self.isUITestDemo {
                        DefaultDataSeeder.seedScreenshotDemoIfNeeded(context: context)
                    }
                    RecurringTransactionService.processDueTransactions(in: context)
                    navigation.consumePendingScanIfNeeded()
                }
                .onOpenURL { url in
                    navigation.handleDeepLink(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: .kepingDidReceivePendingScan)) { _ in
                    navigation.consumePendingScanIfNeeded()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        RecurringTransactionService.processDueTransactions(in: modelContainer.mainContext)
                        navigation.consumePendingScanIfNeeded()
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}
