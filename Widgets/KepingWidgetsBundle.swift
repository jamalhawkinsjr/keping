import SwiftUI
import WidgetKit

@main
struct KepingWidgetsBundle: WidgetBundle {
    var body: some Widget {
        QuickActionWidget()
        if #available(iOS 18.0, *) {
            QuickScanControlWidget()
        }
    }
}
