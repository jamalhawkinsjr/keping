import UIKit
import XCTest
@testable import Keping

final class ReceiptParserTests: XCTestCase {
    private let parser = ReceiptParserService.shared

    // MARK: - Pemasukan (Income)

    func testIncomeMyBCATransferMasukGaji() {
        let blocks: [OCRTextBlock] = [
            OCRTextBlock(text: "myBCA", boundingBox: CGRect(x: 0.40, y: 0.88, width: 0.20, height: 0.03)),
            OCRTextBlock(text: "Uang Masuk", boundingBox: CGRect(x: 0.35, y: 0.82, width: 0.30, height: 0.025)),
            OCRTextBlock(text: "Nominal", boundingBox: CGRect(x: 0.10, y: 0.72, width: 0.20, height: 0.02)),
            OCRTextBlock(text: "Rp 12.500.000,00", boundingBox: CGRect(x: 0.55, y: 0.72, width: 0.35, height: 0.02)),
            OCRTextBlock(text: "Dari: PT Nusantara Digital", boundingBox: CGRect(x: 0.10, y: 0.64, width: 0.65, height: 0.02)),
            OCRTextBlock(text: "Catatan: Gaji Desember 2026", boundingBox: CGRect(x: 0.10, y: 0.58, width: 0.60, height: 0.02)),
            OCRTextBlock(text: "25 Des 2026 09:15 WIB", boundingBox: CGRect(x: 0.10, y: 0.52, width: 0.45, height: 0.02)),
            OCRTextBlock(text: "Saldo Akhir Rp 25.000.000", boundingBox: CGRect(x: 0.10, y: 0.44, width: 0.65, height: 0.02))
        ]

        let parsed = parser.parseBlocks(blocks)
        XCTAssertEqual(parsed.transactionType, .income)
        XCTAssertEqual(parsed.amount, 12_500_000)
        XCTAssertEqual(parsed.suggestedWalletHint, "BCA")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Gaji")
        XCTAssertEqual(parsed.merchant, "PT Nusantara Digital")
        XCTAssertNotNil(parsed.date)
    }

    func testIncomeLivinMandiriKomisi() {
        let lines = [
            "Livin' by Mandiri",
            "Transfer Masuk Berhasil Diterima",
            "Pengirim: Studio Kreatif",
            "Jumlah Rp 1.750.000,-",
            "Berita: Bonus & Komisi Desain",
            "28/12/2026 14:05 WIB"
        ]

        let parsed = parser.parseLines(lines)
        XCTAssertEqual(parsed.transactionType, .income)
        XCTAssertEqual(parsed.amount, 1_750_000)
        XCTAssertEqual(parsed.suggestedWalletHint, "Mandiri")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Bonus & Komisi")
        XCTAssertEqual(parsed.merchant, "Studio Kreatif")
    }

    func testIncomeGoPayRefund() {
        let lines = [
            "GoPay",
            "Refund Berhasil",
            "Dana Masuk Rp 48.500",
            "27-12-2026 18:22"
        ]

        let parsed = parser.parseLines(lines)
        XCTAssertEqual(parsed.transactionType, .income)
        XCTAssertEqual(parsed.amount, 48_500)
        XCTAssertEqual(parsed.suggestedWalletHint, "GoPay")
    }

    // MARK: - Pengeluaran (Expense)

    func testExpenseQRISMyBCACoffeeShop() {
        let blocks: [OCRTextBlock] = [
            OCRTextBlock(text: "myBCA", boundingBox: CGRect(x: 0.40, y: 0.88, width: 0.20, height: 0.03)),
            OCRTextBlock(text: "Pembayaran QRIS Berhasil", boundingBox: CGRect(x: 0.20, y: 0.82, width: 0.60, height: 0.025)),
            OCRTextBlock(text: "Merchant: Fore Coffee Sudirman", boundingBox: CGRect(x: 0.10, y: 0.72, width: 0.75, height: 0.02)),
            OCRTextBlock(text: "Total Bayar", boundingBox: CGRect(x: 0.10, y: 0.64, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "Rp 42.000,00", boundingBox: CGRect(x: 0.62, y: 0.64, width: 0.28, height: 0.02)),
            OCRTextBlock(text: "29/12/2026 08:30 WIB", boundingBox: CGRect(x: 0.10, y: 0.56, width: 0.45, height: 0.02))
        ]

        let parsed = parser.parseBlocks(blocks)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.amount, 42_000)
        XCTAssertEqual(parsed.suggestedWalletHint, "BCA")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Makan & Minum")
        XCTAssertEqual(parsed.merchant, "Fore Coffee Sudirman")
    }

    func testExpenseBRImoTokenPLNWithAdminFee() {
        let lines = [
            "BRImo",
            "Transaksi Berhasil",
            "PLN Prabayar 200K",
            "Nominal Rp 200.000",
            "Biaya Admin Rp 2.500",
            "Total Transaksi Rp 202.500",
            "29 Des 2026 10:12 WIB"
        ]

        let parsed = parser.parseLines(lines)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.amount, 202_500)
        XCTAssertEqual(parsed.adminFee, 2_500)
        XCTAssertEqual(parsed.suggestedWalletHint, "BRI")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Tagihan & Utilitas")
    }

    func testTransferProofExtractsBIFastAndRealtimeTransferFees() {
        let biFastBlocks: [OCRTextBlock] = [
            OCRTextBlock(text: "myBCA", boundingBox: CGRect(x: 0.40, y: 0.90, width: 0.20, height: 0.03)),
            OCRTextBlock(text: "Transfer Berhasil", boundingBox: CGRect(x: 0.28, y: 0.84, width: 0.44, height: 0.025)),
            OCRTextBlock(text: "Penerima: Budi Santoso", boundingBox: CGRect(x: 0.10, y: 0.74, width: 0.60, height: 0.02)),
            OCRTextBlock(text: "Nominal Transfer", boundingBox: CGRect(x: 0.10, y: 0.66, width: 0.35, height: 0.02)),
            OCRTextBlock(text: "Rp 500.000,00", boundingBox: CGRect(x: 0.60, y: 0.66, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "Biaya Transfer", boundingBox: CGRect(x: 0.10, y: 0.60, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "Rp 2.500,00", boundingBox: CGRect(x: 0.65, y: 0.60, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "Total Transaksi", boundingBox: CGRect(x: 0.10, y: 0.54, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "Rp 502.500,00", boundingBox: CGRect(x: 0.60, y: 0.54, width: 0.30, height: 0.02))
        ]

        let biFast = parser.parseBlocks(biFastBlocks)
        XCTAssertEqual(biFast.amount, 502_500)
        XCTAssertEqual(biFast.adminFee, 2_500)
        XCTAssertEqual(biFast.suggestedWalletHint, "BCA")
        XCTAssertEqual(biFast.merchant, "Budi Santoso")

        let realtimeLines = [
            "Livin' by Mandiri",
            "Transfer Berhasil",
            "Tujuan: Bank BNI",
            "Nominal Transfer Rp 1.000.000",
            "Biaya Admin Rp 6.500",
            "Total Bayar Rp 1.006.500"
        ]
        let realtime = parser.parseLines(realtimeLines)
        XCTAssertEqual(realtime.amount, 1_006_500)
        XCTAssertEqual(realtime.adminFee, 6_500)
        XCTAssertEqual(realtime.suggestedWalletHint, "Mandiri")
    }

    func testExpenseOVOGrabCar() {
        let lines = [
            "OVO",
            "Pembayaran Berhasil",
            "Merchant: GrabCar Jakarta",
            "Total Rp 68,500.00",
            "29/12/2026 19:45 WIB"
        ]

        let parsed = parser.parseLines(lines)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.amount, 68_500)
        XCTAssertEqual(parsed.suggestedWalletHint, "OVO")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Transportasi")
        XCTAssertEqual(parsed.merchant, "GrabCar Jakarta")
    }

    func testExpenseAlfamartReceiptIgnoresTunaiAndKembalian() {
        let blocks: [OCRTextBlock] = [
            OCRTextBlock(text: "ALFAMART KEMANG", boundingBox: CGRect(x: 0.25, y: 0.85, width: 0.50, height: 0.025)),
            OCRTextBlock(text: "Susu UHT 1L", boundingBox: CGRect(x: 0.10, y: 0.72, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "22.500", boundingBox: CGRect(x: 0.72, y: 0.72, width: 0.18, height: 0.02)),
            OCRTextBlock(text: "Roti Gandum", boundingBox: CGRect(x: 0.10, y: 0.68, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "18.000", boundingBox: CGRect(x: 0.72, y: 0.68, width: 0.18, height: 0.02)),
            OCRTextBlock(text: "Minyak Goreng 2L", boundingBox: CGRect(x: 0.10, y: 0.64, width: 0.35, height: 0.02)),
            OCRTextBlock(text: "47.000", boundingBox: CGRect(x: 0.72, y: 0.64, width: 0.18, height: 0.02)),
            OCRTextBlock(text: "Total Belanja", boundingBox: CGRect(x: 0.10, y: 0.56, width: 0.30, height: 0.02)),
            OCRTextBlock(text: "87.500", boundingBox: CGRect(x: 0.72, y: 0.56, width: 0.18, height: 0.02)),
            OCRTextBlock(text: "Tunai", boundingBox: CGRect(x: 0.10, y: 0.52, width: 0.20, height: 0.02)),
            OCRTextBlock(text: "100.000", boundingBox: CGRect(x: 0.70, y: 0.52, width: 0.20, height: 0.02)),
            OCRTextBlock(text: "Kembalian", boundingBox: CGRect(x: 0.10, y: 0.48, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "12.500", boundingBox: CGRect(x: 0.72, y: 0.48, width: 0.18, height: 0.02))
        ]

        let parsed = parser.parseBlocks(blocks)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.amount, 87_500)
        XCTAssertEqual(parsed.suggestedCategoryHint, "Belanja Harian")
        XCTAssertEqual(parsed.lineItems.count, 3)
    }

    // MARK: - Split Bill (2-Column Receipts + Proportional Calculation)

    func testSplitBillRamenReceiptWithCommaThousandsAndProportionalTax() {
        let blocks: [OCRTextBlock] = [
            OCRTextBlock(text: "MARUGAME UDON", boundingBox: CGRect(x: 0.28, y: 0.86, width: 0.44, height: 0.03)),
            OCRTextBlock(text: "2 Niku Udon", boundingBox: CGRect(x: 0.10, y: 0.72, width: 0.32, height: 0.02)),
            OCRTextBlock(text: "120,000", boundingBox: CGRect(x: 0.70, y: 0.718, width: 0.18, height: 0.02)),
            OCRTextBlock(text: "1 Curry Udon", boundingBox: CGRect(x: 0.10, y: 0.68, width: 0.32, height: 0.02)),
            OCRTextBlock(text: "60,000", boundingBox: CGRect(x: 0.72, y: 0.678, width: 0.16, height: 0.02)),
            OCRTextBlock(text: "Service 5%", boundingBox: CGRect(x: 0.10, y: 0.60, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "9,000", boundingBox: CGRect(x: 0.74, y: 0.598, width: 0.14, height: 0.02)),
            OCRTextBlock(text: "PPN 11%", boundingBox: CGRect(x: 0.10, y: 0.56, width: 0.25, height: 0.02)),
            OCRTextBlock(text: "20,790", boundingBox: CGRect(x: 0.72, y: 0.558, width: 0.16, height: 0.02)),
            OCRTextBlock(text: "Grand Total", boundingBox: CGRect(x: 0.10, y: 0.50, width: 0.28, height: 0.02)),
            OCRTextBlock(text: "209,790", boundingBox: CGRect(x: 0.70, y: 0.498, width: 0.18, height: 0.02))
        ]

        let parsed = parser.parseBlocks(blocks)
        XCTAssertEqual(parsed.amount, 209_790)
        XCTAssertEqual(parsed.serviceChargeAmount, 9_000)
        XCTAssertEqual(parsed.taxAmount, 20_790)
        XCTAssertEqual(parsed.suggestedCategoryHint, "Makan & Minum")
        XCTAssertEqual(parsed.lineItems.count, 2)
        XCTAssertEqual(parsed.lineItems[0].name, "2x Niku Udon")
        XCTAssertEqual(parsed.lineItems[0].amount, 120_000)
        XCTAssertEqual(parsed.lineItems[1].name, "Curry Udon")
        XCTAssertEqual(parsed.lineItems[1].amount, 60_000)

        let me = SplitParticipant(name: "Saya", isSelf: true)
        let rina = SplitParticipant(name: "Rina", isSelf: false)
        let splitItems = [
            SplitLineItem(name: parsed.lineItems[0].name, amount: parsed.lineItems[0].amount, assignedParticipantIDs: [me.id, rina.id]),
            SplitLineItem(name: parsed.lineItems[1].name, amount: parsed.lineItems[1].amount, assignedParticipantIDs: [rina.id])
        ]
        let shares = SplitBillService.calculateShares(
            items: splitItems,
            participants: [me, rina],
            tax: parsed.taxAmount ?? 0,
            serviceCharge: parsed.serviceChargeAmount ?? 0
        )

        let myTotal = shares.first(where: { $0.participant.isSelf })?.total ?? 0
        let rinaTotal = shares.first(where: { !$0.participant.isSelf })?.total ?? 0
        XCTAssertEqual(myTotal + rinaTotal, 209_790, accuracy: 2)
        XCTAssertEqual(myTotal, 69_930)
        XCTAssertEqual(rinaTotal, 139_860)
    }

    // MARK: - Real Apple Vision OCR End-to-End on Rendered Receipt UIImage

    func testRealVisionOCROnRenderedTwoColumnReceiptImage() async throws {
        let size = CGSize(width: 800, height: 1100)
        let renderer = UIGraphicsImageRenderer(size: size)
        let receiptImage = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 38),
                .foregroundColor: UIColor.black
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 28, weight: .regular),
                .foregroundColor: UIColor.black
            ]
            let rightStyle = NSMutableParagraphStyle()
            rightStyle.alignment = .right
            let rightAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 28, weight: .regular),
                .foregroundColor: UIColor.black,
                .paragraphStyle: rightStyle
            ]

            "KOPI KENANGAN".draw(at: CGPoint(x: 240, y: 70), withAttributes: titleAttrs)
            "29/12/2026 15:10 WIB".draw(at: CGPoint(x: 60, y: 150), withAttributes: bodyAttrs)

            let rows: [(String, String)] = [
                ("1 Kopi Kenangan Mantan", "24.000"),
                ("1 Matcha Latte", "32.000"),
                ("2 Roti Bakar", "44.000"),
                ("Service Charge", "5.000"),
                ("PB1 10%", "10.500"),
                ("TOTAL", "115.500")
            ]

            var y: CGFloat = 260
            for (left, right) in rows {
                left.draw(at: CGPoint(x: 60, y: y), withAttributes: bodyAttrs)
                right.draw(in: CGRect(x: 480, y: y, width: 260, height: 40), withAttributes: rightAttrs)
                y += 70
            }
            "Pembayaran GoPay Berhasil".draw(at: CGPoint(x: 60, y: y + 40), withAttributes: bodyAttrs)
        }

        let parsed = try await parser.parse(image: receiptImage)
        XCTAssertEqual(parsed.transactionType, .expense)
        XCTAssertEqual(parsed.amount, 115_500)
        XCTAssertEqual(parsed.serviceChargeAmount, 5_000)
        XCTAssertEqual(parsed.taxAmount, 10_500)
        XCTAssertEqual(parsed.suggestedWalletHint, "GoPay")
        XCTAssertEqual(parsed.suggestedCategoryHint, "Makan & Minum")
        XCTAssertEqual(parsed.lineItems.count, 3)
        XCTAssertEqual(parsed.lineItems.map(\.amount), [24_000, 32_000, 44_000])
    }
}
