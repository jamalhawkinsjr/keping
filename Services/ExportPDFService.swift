import Foundation
import UIKit

enum ExportPeriod: String, CaseIterable, Identifiable {
    case weekly = "Mingguan"
    case monthly = "Bulanan"
    case yearly = "Tahunan"
    case custom = "Rentang Kustom"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .custom: return "Kustom"
        default: return rawValue
        }
    }

    func dateRange(reference: Date = .now, customStart: Date = .now, customEnd: Date = .now) -> ClosedRange<Date> {
        let calendar = Calendar.current
        switch self {
        case .weekly:
            let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: reference)) ?? reference
            let end = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: reference) ?? reference
            return start...end
        case .monthly:
            let comps = calendar.dateComponents([.year, .month], from: reference)
            let start = calendar.date(from: comps) ?? reference
            let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start) ?? reference
            return start...end
        case .yearly:
            let comps = calendar.dateComponents([.year], from: reference)
            let start = calendar.date(from: comps) ?? reference
            let end = calendar.date(byAdding: DateComponents(year: 1, second: -1), to: start) ?? reference
            return start...end
        case .custom:
            let start = calendar.startOfDay(for: min(customStart, customEnd))
            let end = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: max(customStart, customEnd)) ?? max(customStart, customEnd)
            return start...end
        }
    }
}

enum ExportPDFService {
    private static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private static let margin: CGFloat = 40
    private static let contentWidth: CGFloat = 595.2 - 80
    private static let footerHeight: CGFloat = 34

    private static let brandGreen = UIColor(red: 5/255, green: 76/255, blue: 57/255, alpha: 1)
    private static let inkPrimary = UIColor(red: 17/255, green: 24/255, blue: 39/255, alpha: 1)
    private static let inkSecondary = UIColor(red: 75/255, green: 85/255, blue: 99/255, alpha: 1)
    private static let surfaceMuted = UIColor(red: 248/255, green: 250/255, blue: 252/255, alpha: 1)
    private static let headerTint = UIColor(red: 241/255, green: 245/255, blue: 249/255, alpha: 1)
    private static let hairline = UIColor(red: 226/255, green: 232/255, blue: 240/255, alpha: 1)
    private static let incomeGreen = UIColor(red: 21/255, green: 128/255, blue: 61/255, alpha: 1)
    private static let expenseRed = UIColor(red: 220/255, green: 38/255, blue: 38/255, alpha: 1)
    private static let transferBlue = UIColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 1)

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "dd/MM/yy HH:mm"
        return formatter
    }()

    private static let fileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    static func generatePDFReport(
        transactions: [Transaction],
        range: ClosedRange<Date>,
        logo: UIImage? = UIImage(named: "KepingLogo")
    ) throws -> URL {
        let filtered = transactions
            .filter { range.contains($0.date) }
            .sorted { $0.date > $1.date }

        let analytical = filtered.filter { !$0.isAdjustment && $0.type != .transfer }
        let totalIncome = analytical.filter { $0.type == .income }.reduce(0.0) { $0 + $1.amount }
        let totalExpense = analytical.filter { $0.type == .expense }.reduce(0.0) { $0 + $1.amount }
        let netCashflow = totalIncome - totalExpense
        let savingsRate = totalIncome > 0 ? ((netCashflow / totalIncome) * 100.0) : 0.0

        struct CategoryKey: Hashable {
            let name: String
            let type: TransactionType
        }

        let groupedCategories = Dictionary(grouping: analytical) { tx in
            CategoryKey(name: tx.category?.name ?? "Tanpa Kategori", type: tx.type)
        }
        .map { key, txs -> (name: String, type: TransactionType, count: Int, total: Double, percentage: Double) in
            let sum = txs.reduce(0.0) { $0 + $1.amount }
            let base = key.type == .income ? totalIncome : totalExpense
            let pct = base > 0 ? (sum / base) * 100.0 : 0.0
            return (key.name, key.type, txs.count, sum, pct)
        }
        .sorted { $0.total > $1.total }

        let metadata: [String: Any] = [
            kCGPDFContextCreator as String: "keping",
            kCGPDFContextTitle as String: "Laporan Keuangan Keping"
        ]
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = metadata

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let filename = "Keping_Laporan_\(fileDateFormatter.string(from: range.lowerBound))_\(fileDateFormatter.string(from: range.upperBound)).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

        try renderer.writePDF(to: url) { context in
            var pageNumber = 0
            var cursorY: CGFloat = margin

            func beginNewPage() {
                context.beginPage()
                pageNumber += 1
                cursorY = margin
                drawFooter(pageNumber: pageNumber, in: context.cgContext)
            }

            func ensureSpace(_ needed: CGFloat, repeatHeader: (() -> Void)? = nil) {
                let maxY = pageRect.height - margin - footerHeight
                if cursorY + needed > maxY {
                    beginNewPage()
                    repeatHeader?()
                }
            }

            beginNewPage()

            // Header with Logo
            cursorY = drawHeader(
                at: cursorY,
                range: range,
                logo: logo,
                cgContext: context.cgContext
            )

            // 1. Ringkasan Eksekutif
            cursorY = drawSectionTitle("1. Ringkasan Eksekutif", at: cursorY)
            cursorY = drawSummaryBand(
                at: cursorY,
                income: totalIncome,
                expense: totalExpense,
                net: netCashflow,
                savingsRate: savingsRate,
                transactionCount: filtered.count,
                cgContext: context.cgContext
            )

            // 2. Rekap per Kategori
            ensureSpace(90)
            cursorY = drawSectionTitle("2. Rekap per Kategori", at: cursorY)

            if groupedCategories.isEmpty {
                cursorY = drawEmptyNote("Belum ada transaksi pemasukan atau pengeluaran pada periode ini.", at: cursorY)
            } else {
                let drawCategoryHeader = {
                    cursorY = drawCategoryTableHeader(at: cursorY, cgContext: context.cgContext)
                }
                drawCategoryHeader()

                for item in groupedCategories {
                    ensureSpace(26, repeatHeader: drawCategoryHeader)
                    cursorY = drawCategoryRow(
                        name: item.name,
                        type: item.type,
                        count: item.count,
                        percentage: item.percentage,
                        total: item.total,
                        at: cursorY,
                        cgContext: context.cgContext
                    )
                }
                cursorY += 16
            }

            // 3. Rincian Transaksi Lengkap
            ensureSpace(90)
            cursorY = drawSectionTitle("3. Rincian Transaksi Lengkap (\(filtered.count))", at: cursorY)

            if filtered.isEmpty {
                cursorY = drawEmptyNote("Tidak ada transaksi tercatat pada periode yang dipilih.", at: cursorY)
            } else {
                let drawTxHeader = {
                    cursorY = drawTransactionTableHeader(at: cursorY, cgContext: context.cgContext)
                }
                drawTxHeader()

                for tx in filtered {
                    ensureSpace(28, repeatHeader: drawTxHeader)
                    cursorY = drawTransactionRow(tx, at: cursorY, cgContext: context.cgContext)
                }
            }
        }

        return url
    }

    private static func drawHeader(
        at startY: CGFloat,
        range: ClosedRange<Date>,
        logo: UIImage?,
        cgContext: CGContext
    ) -> CGFloat {
        var textStartX = margin
        let logoSize: CGFloat = 38

        if let logo {
            let logoRect = CGRect(x: margin, y: startY, width: logoSize, height: logoSize)
            let clipPath = UIBezierPath(roundedRect: logoRect, cornerRadius: 9)
            cgContext.saveGState()
            clipPath.addClip()
            logo.draw(in: logoRect)
            cgContext.restoreGState()
            textStartX = margin + logoSize + 12
        }

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .bold),
            .foregroundColor: brandGreen
        ]
        "keping".draw(at: CGPoint(x: textStartX, y: startY - 1), withAttributes: titleAttrs)

        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10, weight: .medium),
            .foregroundColor: inkSecondary
        ]
        "Laporan Keuangan Pribadi (IDR)".draw(at: CGPoint(x: textStartX, y: startY + 23), withAttributes: subAttrs)

        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let periodAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
            .foregroundColor: inkPrimary,
            .paragraphStyle: rightAlign
        ]
        let metaAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .regular),
            .foregroundColor: inkSecondary,
            .paragraphStyle: rightAlign
        ]

        let periodText = "Periode: \(dateFormatter.string(from: range.lowerBound)) s/d \(dateFormatter.string(from: range.upperBound))"
        let printedText = "Dicetak: \(dateTimeFormatter.string(from: .now))"
        let rightRectTop = CGRect(x: margin + 200, y: startY + 4, width: contentWidth - 200, height: 15)
        let rightRectBot = CGRect(x: margin + 200, y: startY + 21, width: contentWidth - 200, height: 14)
        periodText.draw(in: rightRectTop, withAttributes: periodAttrs)
        printedText.draw(in: rightRectBot, withAttributes: metaAttrs)

        let dividerY = startY + logoSize + 14
        cgContext.saveGState()
        cgContext.setStrokeColor(brandGreen.cgColor)
        cgContext.setLineWidth(1.2)
        cgContext.move(to: CGPoint(x: margin, y: dividerY))
        cgContext.addLine(to: CGPoint(x: pageRect.width - margin, y: dividerY))
        cgContext.strokePath()
        cgContext.restoreGState()

        return dividerY + 18
    }

    private static func drawSectionTitle(_ title: String, at y: CGFloat) -> CGFloat {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .bold),
            .foregroundColor: inkPrimary
        ]
        title.draw(at: CGPoint(x: margin, y: y), withAttributes: attrs)
        return y + 20
    }

    private static func drawSummaryBand(
        at y: CGFloat,
        income: Double,
        expense: Double,
        net: Double,
        savingsRate: Double,
        transactionCount: Int,
        cgContext: CGContext
    ) -> CGFloat {
        let bandHeight: CGFloat = 68
        let rect = CGRect(x: margin, y: y, width: contentWidth, height: bandHeight)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 8)

        cgContext.saveGState()
        surfaceMuted.setFill()
        path.fill()
        hairline.setStroke()
        path.lineWidth = 0.75
        path.stroke()
        cgContext.restoreGState()

        let colWidth = contentWidth / 4
        let metrics: [(String, String, UIColor)] = [
            ("Total Pemasukan", CurrencyFormatter.format(income), incomeGreen),
            ("Total Pengeluaran", CurrencyFormatter.format(expense), expenseRed),
            ("Arus Kas Bersih", CurrencyFormatter.format(net, showSign: true), net >= 0 ? incomeGreen : expenseRed),
            ("Savings Rate", String(format: "%.1f%% (%d tx)", savingsRate, transactionCount), inkPrimary)
        ]

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .medium),
            .foregroundColor: inkSecondary
        ]

        for (idx, metric) in metrics.enumerated() {
            let x = margin + CGFloat(idx) * colWidth + 12
            if idx > 0 {
                let divX = margin + CGFloat(idx) * colWidth
                cgContext.saveGState()
                cgContext.setStrokeColor(hairline.cgColor)
                cgContext.setLineWidth(0.75)
                cgContext.move(to: CGPoint(x: divX, y: y + 12))
                cgContext.addLine(to: CGPoint(x: divX, y: y + bandHeight - 12))
                cgContext.strokePath()
                cgContext.restoreGState()
            }

            metric.0.draw(in: CGRect(x: x, y: y + 14, width: colWidth - 18, height: 14), withAttributes: labelAttrs)

            let valueAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: metric.2
            ]
            metric.1.draw(in: CGRect(x: x, y: y + 32, width: colWidth - 18, height: 22), withAttributes: valueAttrs)
        }

        return y + bandHeight + 22
    }

    private static func drawCategoryTableHeader(at y: CGFloat, cgContext: CGContext) -> CGFloat {
        let rowHeight: CGFloat = 22
        let rect = CGRect(x: margin, y: y, width: contentWidth, height: rowHeight)
        cgContext.saveGState()
        headerTint.setFill()
        cgContext.fill(rect)
        cgContext.restoreGState()

        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: inkSecondary
        ]
        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let rightAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: inkSecondary,
            .paragraphStyle: rightAlign
        ]

        let textY = y + 5
        "Kategori".draw(in: CGRect(x: margin + 8, y: textY, width: 170, height: 14), withAttributes: leftAttrs)
        "Tipe".draw(in: CGRect(x: margin + 184, y: textY, width: 76, height: 14), withAttributes: leftAttrs)
        "Jml".draw(in: CGRect(x: margin + 266, y: textY, width: 34, height: 14), withAttributes: rightAttrs)
        "Porsi".draw(in: CGRect(x: margin + 308, y: textY, width: 82, height: 14), withAttributes: leftAttrs)
        "Total (IDR)".draw(in: CGRect(x: margin + 396, y: textY, width: contentWidth - 404, height: 14), withAttributes: rightAttrs)

        return y + rowHeight
    }

    private static func drawCategoryRow(
        name: String,
        type: TransactionType,
        count: Int,
        percentage: Double,
        total: Double,
        at y: CGFloat,
        cgContext: CGContext
    ) -> CGFloat {
        let rowHeight: CGFloat = 24
        let textY = y + 6

        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
            .foregroundColor: inkPrimary
        ]
        let mutedAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .regular),
            .foregroundColor: inkSecondary
        ]
        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let countAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular),
            .foregroundColor: inkSecondary,
            .paragraphStyle: rightAlign
        ]
        let amountAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold),
            .foregroundColor: type == .income ? incomeGreen : inkPrimary,
            .paragraphStyle: rightAlign
        ]

        name.draw(in: CGRect(x: margin + 8, y: textY, width: 170, height: 14), withAttributes: leftAttrs)
        type.rawValue.draw(in: CGRect(x: margin + 184, y: textY, width: 76, height: 14), withAttributes: mutedAttrs)
        "\(count)".draw(in: CGRect(x: margin + 266, y: textY, width: 34, height: 14), withAttributes: countAttrs)

        let pctText = String(format: "%.1f%%", percentage)
        pctText.draw(in: CGRect(x: margin + 308, y: textY, width: 34, height: 14), withAttributes: mutedAttrs)

        let barMaxWidth: CGFloat = 44
        let barRect = CGRect(x: margin + 344, y: y + 10.5, width: barMaxWidth, height: 4)
        let fillWidth = max(2, barMaxWidth * CGFloat(min(max(percentage, 0), 100) / 100.0))
        cgContext.saveGState()
        headerTint.setFill()
        UIBezierPath(roundedRect: barRect, cornerRadius: 2).fill()
        (type == .income ? incomeGreen : brandGreen).setFill()
        UIBezierPath(roundedRect: CGRect(x: barRect.minX, y: barRect.minY, width: fillWidth, height: 4), cornerRadius: 2).fill()
        cgContext.restoreGState()

        CurrencyFormatter.format(total).draw(
            in: CGRect(x: margin + 396, y: textY, width: contentWidth - 404, height: 14),
            withAttributes: amountAttrs
        )

        drawHairline(at: y + rowHeight, cgContext: cgContext)
        return y + rowHeight
    }

    private static func drawTransactionTableHeader(at y: CGFloat, cgContext: CGContext) -> CGFloat {
        let rowHeight: CGFloat = 22
        let rect = CGRect(x: margin, y: y, width: contentWidth, height: rowHeight)
        cgContext.saveGState()
        headerTint.setFill()
        cgContext.fill(rect)
        cgContext.restoreGState()

        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: inkSecondary
        ]
        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let rightAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: inkSecondary,
            .paragraphStyle: rightAlign
        ]

        let textY = y + 5
        "Tanggal".draw(in: CGRect(x: margin + 8, y: textY, width: 76, height: 14), withAttributes: leftAttrs)
        "Kategori & Catatan".draw(in: CGRect(x: margin + 88, y: textY, width: 186, height: 14), withAttributes: leftAttrs)
        "Dompet".draw(in: CGRect(x: margin + 280, y: textY, width: 88, height: 14), withAttributes: leftAttrs)
        "Tipe".draw(in: CGRect(x: margin + 372, y: textY, width: 52, height: 14), withAttributes: leftAttrs)
        "Nominal".draw(in: CGRect(x: margin + 426, y: textY, width: contentWidth - 434, height: 14), withAttributes: rightAttrs)

        return y + rowHeight
    }

    private static func drawTransactionRow(_ tx: Transaction, at y: CGFloat, cgContext: CGContext) -> CGFloat {
        let rowHeight: CGFloat = 26
        let textY = y + 6

        let dateAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .regular),
            .foregroundColor: inkSecondary
        ]
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9, weight: .medium),
            .foregroundColor: inkPrimary
        ]
        let mutedAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .regular),
            .foregroundColor: inkSecondary
        ]

        let amountColor: UIColor
        let amountText: String
        switch tx.type {
        case .income:
            amountColor = incomeGreen
            amountText = CurrencyFormatter.format(tx.amount, showSign: true)
        case .expense:
            amountColor = expenseRed
            amountText = CurrencyFormatter.format(-tx.amount)
        case .transfer:
            amountColor = transferBlue
            amountText = CurrencyFormatter.format(tx.amount)
        }

        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let amountAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: amountColor,
            .paragraphStyle: rightAlign
        ]

        let labelText: String
        if tx.type == .transfer {
            let dest = tx.destinationWallet?.name ?? "Dompet"
            labelText = tx.note.isEmpty ? "Transfer ke \(dest)" : tx.note
        } else if tx.isAdjustment {
            labelText = tx.note.isEmpty ? "Penyesuaian Saldo" : tx.note
        } else {
            let cat = tx.category?.name ?? "Tanpa Kategori"
            labelText = tx.note.isEmpty ? cat : "\(cat): \(tx.note)"
        }

        let walletText: String
        if tx.type == .transfer {
            walletText = "\(tx.wallet?.name ?? "-") > \(tx.destinationWallet?.name ?? "-")"
        } else {
            walletText = tx.wallet?.name ?? "-"
        }

        dateTimeFormatter.string(from: tx.date).draw(in: CGRect(x: margin + 8, y: textY, width: 76, height: 14), withAttributes: dateAttrs)
        labelText.draw(in: CGRect(x: margin + 88, y: textY, width: 186, height: 14), withAttributes: titleAttrs)
        walletText.draw(in: CGRect(x: margin + 280, y: textY, width: 88, height: 14), withAttributes: mutedAttrs)
        tx.type.rawValue.draw(in: CGRect(x: margin + 372, y: textY, width: 52, height: 14), withAttributes: mutedAttrs)
        amountText.draw(in: CGRect(x: margin + 426, y: textY, width: contentWidth - 434, height: 14), withAttributes: amountAttrs)

        drawHairline(at: y + rowHeight, cgContext: cgContext)
        return y + rowHeight
    }

    private static func drawEmptyNote(_ text: String, at y: CGFloat) -> CGFloat {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: inkSecondary
        ]
        text.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 18), withAttributes: attrs)
        return y + 26
    }

    private static func drawHairline(at y: CGFloat, cgContext: CGContext) {
        cgContext.saveGState()
        cgContext.setStrokeColor(hairline.cgColor)
        cgContext.setLineWidth(0.5)
        cgContext.move(to: CGPoint(x: margin, y: y))
        cgContext.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
        cgContext.strokePath()
        cgContext.restoreGState()
    }

    private static func drawFooter(pageNumber: Int, in cgContext: CGContext) {
        let footerY = pageRect.height - margin - 14
        drawHairline(at: footerY - 8, cgContext: cgContext)

        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8, weight: .regular),
            .foregroundColor: inkSecondary
        ]
        "keping | Laporan Keuangan Offline (IDR)".draw(at: CGPoint(x: margin, y: footerY), withAttributes: leftAttrs)

        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        let rightAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 8, weight: .medium),
            .foregroundColor: inkSecondary,
            .paragraphStyle: rightAlign
        ]
        "Halaman \(pageNumber)".draw(in: CGRect(x: pageRect.width - margin - 80, y: footerY, width: 80, height: 12), withAttributes: rightAttrs)
    }
}
