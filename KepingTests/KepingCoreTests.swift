import PDFKit
import SwiftData
import XCTest
@testable import Keping

@MainActor
final class KepingCoreTests: XCTestCase {
    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            Wallet.self,
            Category.self,
            Transaction.self,
            RecurringTransaction.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    func testWalletBalanceAndNetWorthExclusion() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bank = Wallet(name: "BCA", type: .bank, initialBalance: 5_000_000)
        let savings = Wallet(name: "Dana Darurat", type: .savings, initialBalance: 10_000_000, excludeFromNetWorth: true)
        let cc = Wallet(name: "CC Mandiri", type: .creditCard, initialBalance: 0, creditLimit: 10_000_000, statementDay: 20, dueDay: 5)
        context.insert(bank)
        context.insert(savings)
        context.insert(cc)

        let expense = Transaction(amount: 1_200_000, type: .expense, note: "Belanja", wallet: cc)
        let income = Transaction(amount: 2_000_000, type: .income, note: "Bonus", wallet: bank)
        context.insert(expense)
        context.insert(income)
        try context.save()

        XCTAssertEqual(bank.currentBalance, 7_000_000)
        XCTAssertEqual(cc.creditUsed, 1_200_000)
        XCTAssertEqual(cc.creditRemaining, 8_800_000)
        XCTAssertEqual(cc.creditUtilization, 0.12, accuracy: 0.001)

        let dashboardVM = DashboardViewModel()
        // Net worth = 7.000.000 (BCA) - 1.200.000 (CC) = 5.800.000 (savings excluded)
        XCTAssertEqual(dashboardVM.totalNetWorth(wallets: [bank, savings, cc]), 5_800_000)

        // Pay credit card bill
        CreditCardService.payBill(creditCard: cc, from: bank, amount: 1_200_000, in: context)
        XCTAssertEqual(bank.currentBalance, 5_800_000)
        XCTAssertEqual(cc.creditUsed, 0)
        XCTAssertEqual(dashboardVM.totalNetWorth(wallets: [bank, savings, cc]), 5_800_000)
    }

    func testRecurringTransactionGeneration() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bank = Wallet(name: "BCA", type: .bank, initialBalance: 3_000_000)
        context.insert(bank)

        let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: .now)!
        let rule = RecurringTransaction(
            title: "Langganan Cloud",
            amount: 150_000,
            type: .expense,
            frequency: .daily,
            nextDueDate: twoDaysAgo,
            wallet: bank
        )
        context.insert(rule)
        try context.save()

        let created = RecurringTransactionService.processDueTransactions(in: context, now: .now)
        XCTAssertEqual(created, 3)
        XCTAssertEqual(bank.currentBalance, 2_550_000)
        XCTAssertGreaterThan(rule.nextDueDate, .now)
    }

    func testCSVExportStructureAndUTF8BOM() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bank = Wallet(name: "BCA", type: .bank, initialBalance: 1_000_000)
        let food = Category(name: "Makan & Minum", iconName: "fork.knife", colorHex: "#D97706", kind: .expense)
        context.insert(bank)
        context.insert(food)

        let tx = Transaction(amount: 50_000, type: .expense, date: .now, note: "Kopi, Roti", wallet: bank, category: food)
        context.insert(tx)
        try context.save()

        let range = ExportPeriod.monthly.dateRange()
        let url = try ExportCSVService.generateCSVFile(transactions: [tx], range: range, delimiter: .semicolon)
        let rawBytes = try Data(contentsOf: url)
        let content = try String(contentsOf: url, encoding: .utf8)

        XCTAssertTrue(rawBytes.starts(with: [0xEF, 0xBB, 0xBF]))
        XCTAssertTrue(content.contains("1. RINGKASAN EKSEKUTIF"))
        XCTAssertTrue(content.contains("2. REKAP PER KATEGORI"))
        XCTAssertTrue(content.contains("3. RINCIAN TRANSAKSI LENGKAP"))
        XCTAssertTrue(content.contains("Makan & Minum;Pengeluaran;1;50000;100.0"))
        XCTAssertTrue(content.contains("Kopi, Roti"))
    }

    func testBackupJSONExportAndRestoreRoundtrip() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bank = Wallet(name: "Mandiri", type: .bank, initialBalance: 2_000_000)
        let salary = Category(name: "Gaji", iconName: "briefcase", colorHex: "#15803D", kind: .income)
        context.insert(bank)
        context.insert(salary)
        let tx = Transaction(amount: 8_000_000, type: .income, note: "Gaji Bulanan", wallet: bank, category: salary)
        context.insert(tx)
        try context.save()

        let backupURL = try BackupJSONService.exportBackup(from: context)

        let restoredContainer = try makeInMemoryContainer()
        let restoredContext = restoredContainer.mainContext
        let result = try BackupJSONService.restoreBackup(from: backupURL, into: restoredContext)

        XCTAssertEqual(result.wallets, 1)
        XCTAssertEqual(result.transactions, 1)

        let fetchedWallets = try restoredContext.fetch(FetchDescriptor<Wallet>())
        XCTAssertEqual(fetchedWallets.first?.name, "Mandiri")
        XCTAssertEqual(fetchedWallets.first?.currentBalance, 10_000_000)
    }

    func testAnalyticsCustomRangeLongerThan62DaysUsesMonthlyGranularity() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let bank = Wallet(name: "BCA", type: .bank, initialBalance: 0)
        context.insert(bank)

        let vm = AnalyticsViewModel()
        vm.selectedPeriod = .custom
        vm.customStartDate = Calendar.current.date(byAdding: .month, value: -5, to: .now)!
        vm.customEndDate = .now

        let series = vm.cashflowSeries(from: [])
        XCTAssertGreaterThanOrEqual(series.count, 5)
        XCTAssertLessThanOrEqual(series.count, 7)
    }

    func testPDFExportCreatesValidDocumentWithSections() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bank = Wallet(name: "BCA Utama", type: .bank, initialBalance: 5_000_000)
        let food = Category(name: "Makan & Minum", iconName: "fork.knife", colorHex: "#D97706", kind: .expense)
        context.insert(bank)
        context.insert(food)

        let tx = Transaction(amount: 125_000, type: .expense, date: .now, note: "Makan Siang Tim", wallet: bank, category: food)
        context.insert(tx)
        try context.save()

        let range = ExportPeriod.monthly.dateRange()
        let url = try ExportPDFService.generatePDFReport(transactions: [tx], range: range)
        let rawBytes = try Data(contentsOf: url)
        XCTAssertTrue(rawBytes.starts(with: Array("%PDF-".utf8)))

        let doc = try XCTUnwrap(PDFDocument(url: url))
        XCTAssertGreaterThanOrEqual(doc.pageCount, 1)
        let pageText = doc.page(at: 0)?.string ?? ""
        XCTAssertTrue(pageText.contains("keping"))
        XCTAssertTrue(pageText.contains("1. Ringkasan Eksekutif"))
        XCTAssertTrue(pageText.contains("2. Rekap per Kategori"))
        XCTAssertTrue(pageText.contains("3. Rincian Transaksi Lengkap"))
        XCTAssertTrue(pageText.contains("Makan Siang Tim"))
    }
}
