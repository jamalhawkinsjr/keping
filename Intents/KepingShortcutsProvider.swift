import AppIntents

struct KepingShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogScreenshotIntent(),
            phrases: [
                "Catat screenshot di \(.applicationName)",
                "Scan struk di \(.applicationName)",
                "Catat transaksi di \(.applicationName)"
            ],
            shortTitle: "Catat Screenshot",
            systemImageName: "doc.viewfinder"
        )
    }
}
