import Charts
import SwiftData
import SwiftUI

struct AnalyticsView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Category.name) private var categories: [Category]

    @State private var viewModel = AnalyticsViewModel()

    private var summary: (income: Double, expense: Double, net: Double, savingsRate: Double) {
        viewModel.summary(from: transactions)
    }

    private var slices: [CategorySlice] {
        viewModel.expenseSlices(from: transactions)
    }

    private var cashflowPoints: [CashflowPoint] {
        viewModel.cashflowSeries(from: transactions)
    }

    private var budgets: (total: BudgetStatus?, items: [BudgetStatus]) {
        viewModel.monthlyBudgets(categories: categories, transactions: transactions)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Periode", selection: $viewModel.selectedPeriod) {
                        ForEach(ExportPeriod.allCases) { period in
                            Text(period.shortLabel).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)

                    if viewModel.selectedPeriod == .custom {
                        DatePicker("Dari", selection: $viewModel.customStartDate, displayedComponents: .date)
                        DatePicker("Sampai", selection: $viewModel.customEndDate, displayedComponents: .date)
                    }
                }

                Section("Ringkasan Arus Kas") {
                    LabeledContent("Pemasukan") {
                        Text(CurrencyFormatter.format(summary.income))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(KepingTheme.income)
                    }
                    LabeledContent("Pengeluaran") {
                        Text(CurrencyFormatter.format(summary.expense))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(KepingTheme.expense)
                    }
                    LabeledContent("Net Cashflow") {
                        Text(CurrencyFormatter.format(summary.net, showSign: true))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(summary.net >= 0 ? KepingTheme.income : KepingTheme.expense)
                    }
                    LabeledContent("Savings Rate") {
                        Text(String(format: "%.1f%%", summary.savingsRate))
                            .font(.body.weight(.semibold).monospacedDigit())
                            .foregroundStyle(summary.savingsRate >= 20 ? KepingTheme.income : .primary)
                    }
                }

                Section("Komposisi Pengeluaran per Kategori") {
                    if slices.isEmpty {
                        Text("Belum ada pengeluaran pada periode ini.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Chart(slices) { slice in
                            SectorMark(
                                angle: .value("Nominal", slice.amount),
                                innerRadius: .ratio(0.58),
                                angularInset: 1.5
                            )
                            .cornerRadius(4)
                            .foregroundStyle(Color(hex: slice.colorHex))
                        }
                        .frame(height: 210)
                        .padding(.vertical, 8)

                        ForEach(slices) { slice in
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(hex: slice.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(slice.name)
                                    .font(.subheadline)
                                Spacer()
                                Text(String(format: "%.0f%%", slice.percentage))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(CurrencyFormatter.format(slice.amount))
                                    .font(.subheadline.weight(.medium).monospacedDigit())
                            }
                        }
                    }
                }

                Section("Tren Arus Kas") {
                    if cashflowPoints.allSatisfy({ $0.income == 0 && $0.expense == 0 }) {
                        Text("Belum ada aktivitas pemasukan atau pengeluaran pada periode ini.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Chart {
                            ForEach(cashflowPoints) { point in
                                BarMark(
                                    x: .value("Periode", point.label),
                                    y: .value("Pemasukan", point.income)
                                )
                                .foregroundStyle(KepingTheme.income)
                                .position(by: .value("Tipe", "Pemasukan"))

                                BarMark(
                                    x: .value("Periode", point.label),
                                    y: .value("Pengeluaran", point.expense)
                                )
                                .foregroundStyle(KepingTheme.expense)
                                .position(by: .value("Tipe", "Pengeluaran"))
                            }
                        }
                        .chartYAxis {
                            AxisMarks(position: .leading) { value in
                                AxisGridLine()
                                AxisValueLabel {
                                    if let num = value.as(Double.self) {
                                        Text(CurrencyFormatter.compact(num))
                                            .font(.caption2)
                                    }
                                }
                            }
                        }
                        .frame(height: 220)
                        .padding(.vertical, 8)
                    }
                }

                Section {
                    if let total = budgets.total {
                        BudgetProgressRow(status: total)
                    }

                    if budgets.items.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Belum ada anggaran bulanan yang diatur.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            NavigationLink("Atur Anggaran di Kategori") {
                                CategoryManagerView()
                            }
                            .font(.subheadline.weight(.medium))
                        }
                        .padding(.vertical, 4)
                    } else {
                        ForEach(budgets.items) { item in
                            BudgetProgressRow(status: item)
                        }
                    }
                } header: {
                    HStack {
                        Text("Anggaran Bulanan")
                        Spacer()
                        NavigationLink("Kelola") {
                            CategoryManagerView()
                        }
                        .font(.caption.weight(.medium))
                        .textCase(nil)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .contentMargins(.bottom, 88, for: .scrollContent)
            .navigationTitle("Analitik")
        }
    }
}
