import SwiftData
import SwiftUI

@main
struct KepingApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var navigation = AppNavigationViewModel()

    private static let isUITestDemo = CommandLine.arguments.contains("-UITestSeedDemoData")

    private let modelContainer: ModelContainer = {
        let schema = Schema([
            Wallet.self,
            Category.self,
            Transaction.self,
            RecurringTransaction.self,
            SplitReceivable.self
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
                .environment(\.locale, Locale(identifier: "id_ID"))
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
