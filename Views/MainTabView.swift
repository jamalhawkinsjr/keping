import SwiftUI

struct MainTabView: View {
    @Bindable var navigation: AppNavigationViewModel

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $navigation.selectedTab) {
                DashboardView(navigation: navigation)
                    .tabItem {
                        Label("Dashboard", systemImage: "house")
                    }
                    .tag(AppTab.dashboard)

                TransactionListView(navigation: navigation)
                    .tabItem {
                        Label("Transaksi", systemImage: "list.bullet.rectangle")
                    }
                    .tag(AppTab.transactions)

                AnalyticsView()
                    .tabItem {
                        Label("Analitik", systemImage: "chart.pie")
                    }
                    .tag(AppTab.analytics)

                SettingsView()
                    .tabItem {
                        Label("Pengaturan", systemImage: "gearshape")
                    }
                    .tag(AppTab.settings)
            }

            if navigation.selectedTab != .settings {
                FloatingActionButton(
                    onManualEntry: { navigation.openManualEntry() },
                    onScanReceipt: { navigation.openScanner() }
                )
                .padding(.trailing, 20)
                .padding(.bottom, 68)
            }
        }
        .sheet(item: $navigation.activeModal, onDismiss: {
            navigation.handleSheetDismissed()
        }) { modal in
            switch modal {
            case .addTransaction(let prefill):
                TransactionFormView(prefill: prefill)
            case .scanReceipt:
                ReceiptScannerSheet { parsed in
                    navigation.openReview(with: parsed)
                }
            }
        }
    }
}
