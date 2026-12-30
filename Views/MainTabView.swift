import SwiftUI

struct MainTabView: View {
    @AppStorage(AppPreferenceKeys.language) private var languageRaw: String = AppLanguagePreference.indonesian.rawValue
    @Bindable var navigation: AppNavigationViewModel

    private func t(_ id: String, _ en: String) -> String {
        L10n.t(id, en, languageRaw: languageRaw)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $navigation.selectedTab) {
                DashboardView(navigation: navigation)
                    .tabItem {
                        Label(t("Dashboard", "Dashboard"), systemImage: "house")
                    }
                    .tag(AppTab.dashboard)

                TransactionListView(navigation: navigation)
                    .tabItem {
                        Label(t("Transaksi", "Transactions"), systemImage: "list.bullet.rectangle")
                    }
                    .tag(AppTab.transactions)

                AnalyticsView()
                    .tabItem {
                        Label(t("Analitik", "Analytics"), systemImage: "chart.pie")
                    }
                    .tag(AppTab.analytics)

                SettingsView()
                    .tabItem {
                        Label(t("Pengaturan", "Settings"), systemImage: "gearshape")
                    }
                    .tag(AppTab.settings)
            }

            if navigation.selectedTab != .settings {
                FloatingActionButton(
                    onManualEntry: { navigation.openManualEntry() },
                    onScanReceipt: { navigation.openScanner() },
                    onSplitBill: { navigation.openSplitBill() }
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
                ReceiptScannerSheet(
                    onParsedForTransaction: { parsed in
                        navigation.openReview(with: parsed)
                    },
                    onParsedForSplitBill: { parsed in
                        navigation.openSplitBill(with: parsed)
                    }
                )
            case .splitBill(let prefill):
                SplitBillSheet(prefill: prefill)
            }
        }
    }
}
