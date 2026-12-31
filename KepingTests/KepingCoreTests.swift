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
            RecurringTransaction.self,
            SplitReceivable.self,
            WalletValueSnapshot.self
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
        XCTAssertEqual(dashboardVM.totalNetWorth(wallets: [bank, savings, cc]), 5_800_000)

        CreditCardService.payBill(creditCard: cc, from: bank, amount: 1_200_000, in: context)
        XCTAssertEqual(bank.currentBalance, 5_800_000)
        XCTAssertEqual(cc.creditUsed, 0)
        XCTAssertEqual(dashboardVM.totalNetWorth(wallets: [bank, savings, cc]), 5_800_000)
    }

    func testTransferWithAdminFeeDeductsFromSourceOnly() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bca = Wallet(name: "BCA Utama", type: .bank, initialBalance: 2_000_000)
        let gopay = Wallet(name: "GoPay", type: .eWallet, initialBalance: 100_000)
        context.insert(bca)
        context.insert(gopay)

        let transfer = Transaction(
            amount: 500_000,
            adminFee: 2_500,
            type: .transfer,
            note: "Top up GoPay",
            wallet: bca,
            destinationWallet: gopay
        )
        context.insert(transfer)
        try context.save()

        XCTAssertEqual(bca.currentBalance, 1_497_500)
        XCTAssertEqual(gopay.currentBalance, 600_000)
    }

    func testSmartOCRDetectsWalletCategoryAndLineItems() {
        let lines = [
            "INDOMARET SUDIRMAN",
            "29/12/2026 14:20 WIB",
            "Kopi Susu Botol 15.000",
            "Roti Tawar 25.000",
            "PPN 4.000",
            "Total Bayar Rp 44.000,00",
            "Pembayaran GoPay Berhasil"
        ]

        let parsed = ReceiptParserService.shared.parseLines(lines)
        XCTAssertEqual(parsed.amount, 44_000)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.suggestedWalletHint, "GoPay")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Belanja Harian")
        XCTAssertEqual(parsed.taxAmount, 4_000)
        XCTAssertEqual(parsed.lineItems.count, 2)
    }

    func testTwoColumnRestaurantReceiptOCRReconstructsAllItemsAndCharges() {
        // Simulates Apple Vision returning left column and right column as separate observations with slight paper tilt
        let blocks: [OCRTextBlock] = [
            OCRTextBlock(text: "COSTÉSS", boundingBox: CGRect(x: 0.30, y: 0.72, width: 0.30, height: 0.04)),
            OCRTextBlock(text: "cafe & bar", boundingBox: CGRect(x: 0.38, y: 0.68, width: 0.16, height: 0.02)),
            OCRTextBlock(text: "P: 021-5799 8268", boundingBox: CGRect(x: 0.34, y: 0.58, width: 0.24, height: 0.02)),
            OCRTextBlock(text: "Time", boundingBox: CGRect(x: 0.11, y: 0.50, width: 0.10, height: 0.02)),
            OCRTextBlock(text: "15/12/2026 21:38:36", boundingBox: CGRect(x: 0.52, y: 0.50, width: 0.28, height: 0.02)),
            OCRTextBlock(text: "Pre-settlement Bill", boundingBox: CGRect(x: 0.18, y: 0.42, width: 0.52, height: 0.025)),
            // Left column items
            OCRTextBlock(text: "1 Milo Dinosaur", boundingBox: CGRect(x: 0.11, y: 0.36, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "1 Ice Chocolate", boundingBox: CGRect(x: 0.11, y: 0.335, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "1 lychee tea", boundingBox: CGRect(x: 0.11, y: 0.31, width: 0.20, height: 0.02)),
            OCRTextBlock(text: "2 Lemon Tea", boundingBox: CGRect(x: 0.11, y: 0.285, width: 0.20, height: 0.02)),
            OCRTextBlock(text: "1 Hazelnut Latte", boundingBox: CGRect(x: 0.11, y: 0.26, width: 0.26, height: 0.02)),
            // Right column prices (returned separately by Vision, slightly tilted)
            OCRTextBlock(text: "55.000", boundingBox: CGRect(x: 0.72, y: 0.357, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "45.000", boundingBox: CGRect(x: 0.72, y: 0.332, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "40.000", boundingBox: CGRect(x: 0.72, y: 0.307, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "70.000", boundingBox: CGRect(x: 0.72, y: 0.282, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "45.000", boundingBox: CGRect(x: 0.72, y: 0.257, width: 0.12, height: 0.02)),
            // Totals section (left & right separate)
            OCRTextBlock(text: "Service Charge", boundingBox: CGRect(x: 0.11, y: 0.22, width: 0.22, height: 0.02)),
            OCRTextBlock(text: "25.500", boundingBox: CGRect(x: 0.72, y: 0.217, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "Subtotal", boundingBox: CGRect(x: 0.11, y: 0.195, width: 0.14, height: 0.02)),
            OCRTextBlock(text: "280.500", boundingBox: CGRect(x: 0.71, y: 0.192, width: 0.13, height: 0.02)),
            OCRTextBlock(text: "PB1 10%", boundingBox: CGRect(x: 0.11, y: 0.17, width: 0.14, height: 0.02)),
            OCRTextBlock(text: "28.050", boundingBox: CGRect(x: 0.72, y: 0.167, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "TOTAL", boundingBox: CGRect(x: 0.11, y: 0.145, width: 0.12, height: 0.02)),
            OCRTextBlock(text: "308.550", boundingBox: CGRect(x: 0.71, y: 0.142, width: 0.13, height: 0.02))
        ]

        let parsed = ReceiptParserService.shared.parseBlocks(blocks)
        XCTAssertEqual(parsed.merchant, "COSTÉSS")
        XCTAssertEqual(parsed.amount, 308_550)
        XCTAssertEqual(parsed.serviceChargeAmount, 25_500)
        XCTAssertEqual(parsed.taxAmount, 28_050)
        XCTAssertEqual(parsed.suggestedCategoryHint, "Makan & Minum")
        XCTAssertEqual(parsed.lineItems.count, 5)
        XCTAssertEqual(parsed.lineItems.map(\.name), [
            "Milo Dinosaur",
            "Ice Chocolate",
            "lychee tea",
            "2x Lemon Tea",
            "Hazelnut Latte"
        ])
        XCTAssertEqual(parsed.lineItems.map(\.amount), [55_000, 45_000, 40_000, 70_000, 45_000])
    }

    func testTiltedReceiptWithZeroTaxAndSmallPriceItems() {
        // Simulates a portrait photo (9:16) tilted downward to the right (~5 degrees)
        let aspect = 9.0 / 16.0
        let angle = -5.0 * .pi / 180.0
        let rowSlopePerUnitX = aspect * tan(angle)

        func tiltedBlock(_ text: String, x: Double, baseY: Double, width: Double, height: Double = 0.015) -> OCRTextBlock {
            let midX = x + width / 2.0
            let shiftedMidY = baseY + (midX - 0.5) * rowSlopePerUnitX
            return OCRTextBlock(
                text: text,
                boundingBox: CGRect(x: x, y: shiftedMidY - height / 2.0, width: width, height: height),
                baselineAngle: width >= 0.06 ? angle : nil
            )
        }

        let blocks: [OCRTextBlock] = [
            tiltedBlock("Viera Oleh-Oleh", x: 0.35, baseY: 0.72, width: 0.25),
            tiltedBlock("Tanggal", x: 0.24, baseY: 0.62, width: 0.12),
            tiltedBlock(": 23/12/2026 17.10.43", x: 0.42, baseY: 0.62, width: 0.28),
            tiltedBlock("1x M - BUDE PANDAU PASTEL FR 35", x: 0.23, baseY: 0.55, width: 0.36),
            tiltedBlock("Rp 39.000", x: 0.62, baseY: 0.55, width: 0.12),
            tiltedBlock("1x V - KETAN TALAM DURIAN", x: 0.23, baseY: 0.525, width: 0.30),
            tiltedBlock("Rp 45.000", x: 0.62, baseY: 0.525, width: 0.12),
            tiltedBlock("1x V - BROWNIES PANGGANG LUMER", x: 0.23, baseY: 0.50, width: 0.34),
            tiltedBlock("Rp 59.000", x: 0.62, baseY: 0.50, width: 0.12),
            tiltedBlock("5x V - BRONDONG SATUAN", x: 0.23, baseY: 0.475, width: 0.28),
            tiltedBlock("Rp 75.000", x: 0.62, baseY: 0.475, width: 0.12),
            tiltedBlock("1x C - KOTAK BRONDONG", x: 0.23, baseY: 0.45, width: 0.26),
            tiltedBlock("Rp 0", x: 0.67, baseY: 0.45, width: 0.07),
            tiltedBlock("1x C - PAPERBAG JADUL", x: 0.23, baseY: 0.425, width: 0.26),
            tiltedBlock("Rp 20.000", x: 0.62, baseY: 0.425, width: 0.12),
            tiltedBlock("1x C - PLASTIK VIERA UKURAN XL", x: 0.23, baseY: 0.40, width: 0.34),
            tiltedBlock("Rp 500", x: 0.64, baseY: 0.40, width: 0.10),
            tiltedBlock("Subtotal", x: 0.23, baseY: 0.35, width: 0.12),
            tiltedBlock("Rp 238.500", x: 0.60, baseY: 0.35, width: 0.14),
            tiltedBlock("Pajak", x: 0.23, baseY: 0.325, width: 0.10),
            tiltedBlock("Rp 0", x: 0.67, baseY: 0.325, width: 0.07),
            tiltedBlock("TOTAL", x: 0.23, baseY: 0.30, width: 0.10),
            tiltedBlock("Rp 238.500", x: 0.60, baseY: 0.30, width: 0.14),
            tiltedBlock("CASH", x: 0.25, baseY: 0.25, width: 0.08),
            tiltedBlock("Rp 240.000", x: 0.60, baseY: 0.25, width: 0.14),
            tiltedBlock("Total Bayar", x: 0.23, baseY: 0.225, width: 0.16),
            tiltedBlock("Rp 240.000", x: 0.60, baseY: 0.225, width: 0.14),
            tiltedBlock("Kembalian", x: 0.23, baseY: 0.20, width: 0.14),
            tiltedBlock("Rp 1.500", x: 0.63, baseY: 0.20, width: 0.11)
        ]

        let parsed = ReceiptParserService.shared.parseBlocks(blocks, imageAspectRatio: aspect)
        XCTAssertEqual(parsed.amount, 238_500)
        XCTAssertNil(parsed.taxAmount)
        XCTAssertNil(parsed.serviceChargeAmount)
        XCTAssertEqual(parsed.lineItems.count, 6)
        XCTAssertEqual(parsed.lineItems.map(\.amount), [39_000, 45_000, 59_000, 75_000, 20_000, 500])
        XCTAssertEqual(parsed.lineItems.reduce(0.0) { $0 + $1.amount }, 238_500)
    }

    func testComplexThreeColumnRestaurantReceiptWithServiceAndPB1() {
        let lines = [
            "UNION BRASSERIE & BAKERY",
            "Plaza Senayan Lt. 1",
            "Table: 14  18/12/2026 19:45",
            "2  Truffle Fries       95.000   190.000",
            "1  Red Velvet Cake     85.000    85.000",
            "1  Crispy Duck        185.000   185.000",
            "2  Iced Lychee Tea     45.000    90.000",
            "Subtotal                        550.000",
            "Service Charge 7%                38.500",
            "PB1 10%                          58.850",
            "Rounding                            150",
            "GRAND TOTAL                     647.500"
        ]

        let parsed = ReceiptParserService.shared.parseLines(lines)
        XCTAssertEqual(parsed.merchant, "UNION BRASSERIE & BAKERY")
        XCTAssertEqual(parsed.amount, 647_500)
        XCTAssertEqual(parsed.serviceChargeAmount, 38_500)
        XCTAssertEqual(parsed.taxAmount, 58_850)
        XCTAssertEqual(parsed.lineItems.count, 4)
        XCTAssertEqual(parsed.lineItems.map(\.name), [
            "2x Truffle Fries",
            "Red Velvet Cake",
            "Crispy Duck",
            "2x Iced Lychee Tea"
        ])
        XCTAssertEqual(parsed.lineItems.map(\.amount), [190_000, 85_000, 185_000, 90_000])

        let me = SplitParticipant(name: "Saya", isSelf: true)
        let budi = SplitParticipant(name: "Budi", isSelf: false)
        let splitItems = [
            SplitLineItem(name: "2x Truffle Fries", amount: 190_000, assignedParticipantIDs: [me.id, budi.id]),
            SplitLineItem(name: "Red Velvet Cake", amount: 85_000, assignedParticipantIDs: [me.id]),
            SplitLineItem(name: "Crispy Duck", amount: 185_000, assignedParticipantIDs: [budi.id]),
            SplitLineItem(name: "2x Iced Lychee Tea", amount: 90_000, assignedParticipantIDs: [me.id, budi.id])
        ]
        let shares = SplitBillService.calculateShares(
            items: splitItems,
            participants: [me, budi],
            tax: parsed.taxAmount ?? 0,
            serviceCharge: parsed.serviceChargeAmount ?? 0
        )
        let totalSplit = shares.reduce(0.0) { $0 + $1.total }
        XCTAssertEqual(totalSplit, 647_350, accuracy: 2.0)
    }

    func testTwoLineMinimarketReceiptWithDiscountAndPPN() {
        let lines = [
            "INDOMARET TEBET BARAT",
            "29/12/2026 11:15:02",
            "INDOMILK UHT COKLAT 1L",
            "2   18.500    37.000",
            "ROTI TAWAR SARI ROTI",
            "1   16.000    16.000",
            "AQUA BOTOL 600ML",
            "3 x 4.000     12.000",
            "Hemat        (5.000)",
            "DPP           54.054",
            "PPN 11%        5.946",
            "TOTAL         60.000",
            "TUNAI        100.000",
            "KEMBALIAN     40.000"
        ]

        let parsed = ReceiptParserService.shared.parseLines(lines)
        XCTAssertEqual(parsed.amount, 60_000)
        XCTAssertEqual(parsed.taxAmount, 5_946)
        XCTAssertEqual(parsed.discountAmount, 5_000)
        XCTAssertEqual(parsed.suggestedCategoryHint, "Belanja Harian")
        XCTAssertEqual(parsed.lineItems.count, 3)
        XCTAssertEqual(parsed.lineItems.map(\.name), [
            "2x INDOMILK UHT COKLAT 1L",
            "ROTI TAWAR SARI ROTI",
            "3x AQUA BOTOL 600ML"
        ])
        XCTAssertEqual(parsed.lineItems.map(\.amount), [37_000, 16_000, 12_000])
    }

    func testFoodDeliveryScreenshotWithDeliveryAndPlatformFees() {
        let lines = [
            "GoFood",
            "Ayam Geprek Bensu - Tebet",
            "29 Des 2026 12:35 WIB",
            "2x Paket Geprek Leleh Rp 64.000",
            "1x Es Teh Manis Rp 8.000",
            "Subtotal Rp 72.000",
            "Ongkos Kirim Rp 12.000",
            "Biaya Jasa Aplikasi Rp 4.000",
            "Diskon Makanan -Rp 15.000",
            "Total Pembayaran Rp 73.000",
            "Dibayar dengan GoPay"
        ]

        let parsed = ReceiptParserService.shared.parseLines(lines)
        XCTAssertEqual(parsed.amount, 73_000)
        XCTAssertEqual(parsed.serviceChargeAmount, 16_000)
        XCTAssertEqual(parsed.discountAmount, 15_000)
        XCTAssertEqual(parsed.suggestedWalletHint, "GoPay")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Makan & Minum")
        XCTAssertEqual(parsed.lineItems.count, 2)
        XCTAssertEqual(parsed.lineItems.map(\.name), ["2x Paket Geprek Leleh", "Es Teh Manis"])
        XCTAssertEqual(parsed.lineItems.map(\.amount), [64_000, 8_000])

        let me = SplitParticipant(name: "Saya", isSelf: true)
        let rani = SplitParticipant(name: "Rani", isSelf: false)
        let splitItems = [
            SplitLineItem(name: "2x Paket Geprek Leleh", amount: 64_000, assignedParticipantIDs: [me.id, rani.id]),
            SplitLineItem(name: "Es Teh Manis", amount: 8_000, assignedParticipantIDs: [me.id])
        ]
        let shares = SplitBillService.calculateShares(
            items: splitItems,
            participants: [me, rani],
            tax: parsed.taxAmount ?? 0,
            serviceCharge: parsed.serviceChargeAmount ?? 0,
            discount: parsed.discountAmount ?? 0
        )
        let totalSplit = shares.reduce(0.0) { $0 + $1.total }
        XCTAssertEqual(totalSplit, 73_000, accuracy: 2.0)
    }

    func testHeavilyTiltedReceiptWithSeparateCurrencyBlocksAndHyphenatedNames() {
        // 8-degree downward tilt to the right with separate "Rp" and numeric blocks
        let aspect = 9.0 / 16.0
        let angle = -8.0 * .pi / 180.0
        let slope = aspect * tan(angle)

        func tilted(_ text: String, x: Double, baseY: Double, width: Double, height: Double = 0.014) -> OCRTextBlock {
            let midX = x + width / 2.0
            let shiftedMidY = baseY + (midX - 0.5) * slope
            return OCRTextBlock(
                text: text,
                boundingBox: CGRect(x: x, y: shiftedMidY - height / 2.0, width: width, height: height),
                baselineAngle: width >= 0.06 ? angle : nil
            )
        }

        let blocks: [OCRTextBlock] = [
            tilted("WARUNG SATE KHAS", x: 0.30, baseY: 0.74, width: 0.32),
            tilted("1x Sate Ayam - 5 Tusuk", x: 0.16, baseY: 0.58, width: 0.34),
            tilted("Rp", x: 0.64, baseY: 0.58, width: 0.04),
            tilted("45.000", x: 0.69, baseY: 0.58, width: 0.10),
            tilted("2x Es Jeruk Manis", x: 0.16, baseY: 0.55, width: 0.28),
            tilted("Rp", x: 0.64, baseY: 0.55, width: 0.04),
            tilted("24.000", x: 0.69, baseY: 0.55, width: 0.10),
            tilted("1x Kerupuk Putih", x: 0.16, baseY: 0.52, width: 0.26),
            tilted("Rp", x: 0.64, baseY: 0.52, width: 0.04),
            tilted("500", x: 0.72, baseY: 0.52, width: 0.07),
            tilted("TOTAL", x: 0.16, baseY: 0.46, width: 0.12),
            tilted("Rp", x: 0.64, baseY: 0.46, width: 0.04),
            tilted("69.500", x: 0.69, baseY: 0.46, width: 0.10)
        ]

        let parsed = ReceiptParserService.shared.parseBlocks(blocks, imageAspectRatio: aspect)
        XCTAssertEqual(parsed.amount, 69_500)
        XCTAssertEqual(parsed.lineItems.count, 3)
        XCTAssertEqual(parsed.lineItems.map(\.name), [
            "Sate Ayam - 5 Tusuk",
            "2x Es Jeruk Manis",
            "Kerupuk Putih"
        ])
        XCTAssertEqual(parsed.lineItems.map(\.amount), [45_000, 24_000, 500])
    }

    func testSplitBillAndSettlementPreservesAnalytics() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bca = Wallet(name: "BCA Utama", type: .bank, initialBalance: 1_000_000)
        let food = Category(name: "Makan & Minum", iconName: "fork.knife", colorHex: "#D97706", kind: .expense)
        context.insert(bca)
        context.insert(food)

        let me = SplitParticipant(name: "Saya", isSelf: true)
        let dimas = SplitParticipant(name: "Dimas", isSelf: false)

        let items = [
            SplitLineItem(name: "Nasi Goreng", amount: 50_000, assignedParticipantIDs: [me.id]),
            SplitLineItem(name: "Sate Ayam", amount: 100_000, assignedParticipantIDs: [dimas.id])
        ]
        // Tax 15.000 + Service 15.000 = 30.000 -> proportional: me gets 10.000 (total 60.000), dimas gets 20.000 (total 120.000)
        let shares = SplitBillService.calculateShares(
            items: items,
            participants: [me, dimas],
            tax: 15_000,
            serviceCharge: 15_000
        )

        XCTAssertEqual(shares.first(where: { $0.participant.isSelf })?.total, 60_000)
        XCTAssertEqual(shares.first(where: { !$0.participant.isSelf })?.total, 120_000)

        SplitBillService.recordSplitBill(
            title: "Makan Malam Tim",
            date: .now,
            wallet: bca,
            category: food,
            receiptFilename: nil,
            shares: shares,
            in: context
        )

        // Full 180.000 left BCA, but Analytics only counts 60.000 as my expense
        XCTAssertEqual(bca.currentBalance, 820_000)

        let allTxsBefore = try context.fetch(FetchDescriptor<Transaction>())
        let analyticsVM = AnalyticsViewModel()
        let summaryBefore = analyticsVM.summary(from: allTxsBefore)
        XCTAssertEqual(summaryBefore.expense, 60_000)
        XCTAssertEqual(summaryBefore.income, 0)

        let receivables = try context.fetch(FetchDescriptor<SplitReceivable>())
        XCTAssertEqual(receivables.count, 1)
        XCTAssertFalse(receivables[0].isSettled)

        // Dimas pays back 120.000 -> BCA returns to 940.000, Analytics stays income=0, expense=60.000
        SplitBillService.settle(receivable: receivables[0], into: bca, in: context)
        XCTAssertTrue(receivables[0].isSettled)
        XCTAssertEqual(bca.currentBalance, 940_000)

        let allTxsAfter = try context.fetch(FetchDescriptor<Transaction>())
        let summaryAfter = analyticsVM.summary(from: allTxsAfter)
        XCTAssertEqual(summaryAfter.expense, 60_000)
        XCTAssertEqual(summaryAfter.income, 0)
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

    func testInvestmentWalletProfitLossPercentageAndSnapshots() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bibit = Wallet(name: "Bibit RDPU", type: .investment, initialBalance: 10_000_000)
        context.insert(bibit)

        // Gain +15% (+1.500.000) via Edit Saldo adjustment
        let gainAdj = Transaction(amount: 1_500_000, type: .income, note: "Update nilai investasi", isAdjustment: true, wallet: bibit)
        let snap1 = WalletValueSnapshot(value: 11_500_000, note: "Update nilai investasi", wallet: bibit)
        context.insert(gainAdj)
        context.insert(snap1)
        try context.save()

        XCTAssertEqual(bibit.currentBalance, 11_500_000)
        XCTAssertEqual(bibit.profitLossAmount, 1_500_000)
        XCTAssertEqual(bibit.profitLossPercentage, 15.0, accuracy: 0.01)
        XCTAssertEqual(bibit.valueSnapshots.count, 1)

        // Drop to 9.500.000 (-5% / -500.000 from initial 10.000.000)
        let lossAdj = Transaction(amount: 2_000_000, type: .expense, note: "Koreksi pasar", isAdjustment: true, wallet: bibit)
        let snap2 = WalletValueSnapshot(value: 9_500_000, note: "Koreksi pasar", wallet: bibit)
        context.insert(lossAdj)
        context.insert(snap2)
        try context.save()

        XCTAssertEqual(bibit.currentBalance, 9_500_000)
        XCTAssertEqual(bibit.profitLossAmount, -500_000)
        XCTAssertEqual(bibit.profitLossPercentage, -5.0, accuracy: 0.01)
        XCTAssertEqual(bibit.valueSnapshots.count, 2)
    }
}
