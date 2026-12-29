import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 18.0, *)
struct OpenKepingScannerIntent: AppIntent {
    static var title: LocalizedStringResource = "Buka Scanner Keping"
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingScanStore.markOpenScanner()
        NotificationCenter.default.post(name: .kepingDidReceivePendingScan, object: nil)
        return .result()
    }
}

@available(iOS 18.0, *)
struct QuickScanControlWidget: ControlWidget {
    static let kind = "KepingQuickScanControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenKepingScannerIntent()) {
                Label("Scan Struk Keping", systemImage: "doc.viewfinder")
            }
        }
        .displayName("Scan Struk Keping")
        .description("Buka Keping langsung untuk scan struk atau screenshot transaksi.")
    }
}
