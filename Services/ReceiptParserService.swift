import Foundation
import ImageIO
import UIKit
import Vision

struct OCRTextBlock: Equatable, Sendable {
    var text: String
    var boundingBox: CGRect
    var baselineAngle: Double? = nil
}

struct ParsedReceiptLineItem: Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var amount: Double
}

struct ParsedReceiptData: Equatable, Sendable {
    var amount: Double?
    var date: Date?
    var merchant: String
    var transactionType: TransactionType
    var rawText: String
    var receiptFilename: String?
    var suggestedWalletHint: String? = nil
    var suggestedCategoryHint: String? = nil
    var lineItems: [ParsedReceiptLineItem] = []
    var taxAmount: Double? = nil
    var serviceChargeAmount: Double? = nil
    var discountAmount: Double? = nil
    var adminFee: Double? = nil
}

enum ReceiptParserError: LocalizedError {
    case invalidImage
    case noTextDetected

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Gambar tidak dapat dibaca. Coba pilih gambar lain."
        case .noTextDetected:
            return "Tidak ada teks yang terdeteksi pada gambar ini."
        }
    }
}

final class ReceiptParserService: Sendable {
    static let shared = ReceiptParserService()

    func parse(image: UIImage) async throws -> ParsedReceiptData {
        guard let cgImage = image.cgImage else {
            throw ReceiptParserError.invalidImage
        }

        let orientation = Self.cgImageOrientation(from: image.imageOrientation)
        let aspectRatio = Self.orientedAspectRatio(for: cgImage, orientation: orientation)
        let blocks = try await recognizeTextBlocks(from: cgImage, orientation: orientation, aspectRatio: aspectRatio)
        guard !blocks.isEmpty else {
            throw ReceiptParserError.noTextDetected
        }

        return parseBlocks(blocks, imageAspectRatio: aspectRatio)
    }

    func parseBlocks(_ blocks: [OCRTextBlock], imageAspectRatio: Double = 1.0) -> ParsedReceiptData {
        let reconstructedLines = reconstructVisualRows(from: blocks, imageAspectRatio: imageAspectRatio)
        return parseLines(reconstructedLines)
    }

    func parseLines(_ lines: [String]) -> ParsedReceiptData {
        let rawText = lines.joined(separator: "\n")
        let amount = extractAmount(from: lines)
        let date = extractDate(from: rawText)
        let type = detectTransactionType(from: rawText)
        let merchant = extractMerchant(from: lines)
        let walletHint = detectWalletHint(from: rawText)
        let categoryHint = detectCategoryHint(from: rawText, merchant: merchant, type: type)
        let taxAmount = extractCharge(from: lines, keywords: ["pb1", "pb 1", "ppn", "pajak", "tax", "vat"])
        let serviceAmount = extractCharge(
            from: lines,
            keywords: [
                "service charge", "service", "layanan", "biaya layanan",
                "biaya jasa", "biaya penanganan", "platform fee",
                "ongkos kirim", "ongkir", "delivery fee", "biaya pengiriman", "svc"
            ],
            sumAll: true
        )
        let discountAmount = extractCharge(
            from: lines,
            keywords: ["diskon", "discount", "potongan", "voucher", "hemat", "promo", "disc ", "disc."],
            sumAll: true
        )
        let adminFee = extractCharge(from: lines, keywords: ["biaya transfer", "biaya admin", "biaya bi-fast", "biaya transaksi", "admin fee", "biaya"])
        let lineItems = extractLineItems(from: lines)

        return ParsedReceiptData(
            amount: amount,
            date: date,
            merchant: merchant,
            transactionType: type,
            rawText: rawText,
            receiptFilename: nil,
            suggestedWalletHint: walletHint,
            suggestedCategoryHint: categoryHint,
            lineItems: lineItems,
            taxAmount: taxAmount,
            serviceChargeAmount: serviceAmount,
            discountAmount: discountAmount,
            adminFee: adminFee
        )
    }

    func reconstructVisualRows(from blocks: [OCRTextBlock], imageAspectRatio: Double = 1.0) -> [String] {
        let cleaned = blocks
            .map {
                OCRTextBlock(
                    text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    boundingBox: $0.boundingBox,
                    baselineAngle: $0.baselineAngle
                )
            }
            .filter { !$0.text.isEmpty }

        let validAngles = cleaned.compactMap(\.baselineAngle).sorted()
        let skewAngle = validAngles.isEmpty ? 0.0 : validAngles[validAngles.count / 2]
        let rotation = -skewAngle
        let cosR = cos(rotation)
        let sinR = sin(rotation)
        let aspect = max(imageAspectRatio, 0.1)

        struct ProjectedBlock {
            let block: OCRTextBlock
            let deskewedX: Double
            let deskewedY: Double
            let height: Double
        }

        let projected: [ProjectedBlock] = cleaned.map { block in
            let dx = (Double(block.boundingBox.midX) - 0.5) * aspect
            let dy = Double(block.boundingBox.midY) - 0.5
            let rx = (dx * cosR - dy * sinR) / aspect + 0.5
            let ry = dx * sinR + dy * cosR + 0.5
            return ProjectedBlock(
                block: block,
                deskewedX: rx,
                deskewedY: ry,
                height: max(Double(block.boundingBox.height), 0.012)
            )
        }

        // Vision boundingBox uses normalized bottom-left origin (larger Y = higher on page)
        let sortedTopToBottom = projected.sorted { lhs, rhs in
            if abs(lhs.deskewedY - rhs.deskewedY) > 0.004 {
                return lhs.deskewedY > rhs.deskewedY
            }
            return lhs.deskewedX < rhs.deskewedX
        }

        var rows: [[ProjectedBlock]] = []
        for item in sortedTopToBottom {
            var bestRowIndex: Int?
            var bestDistance = Double.greatestFiniteMagnitude

            for (index, row) in rows.enumerated() {
                let avgY = row.reduce(0.0) { $0 + $1.deskewedY } / Double(row.count)
                let avgHeight = row.reduce(0.0) { $0 + $1.height } / Double(row.count)
                let tolerance = max(max(item.height, avgHeight) * 0.65, 0.010)
                let distance = abs(item.deskewedY - avgY)
                if distance <= tolerance && distance < bestDistance {
                    bestDistance = distance
                    bestRowIndex = index
                }
            }

            if let bestRowIndex {
                rows[bestRowIndex].append(item)
            } else {
                rows.append([item])
            }
        }

        return rows
            .sorted { lhs, rhs in
                let lhsY = lhs.reduce(0.0) { $0 + $1.deskewedY } / Double(lhs.count)
                let rhsY = rhs.reduce(0.0) { $0 + $1.deskewedY } / Double(rhs.count)
                return lhsY > rhsY
            }
            .map { row in
                row.sorted { $0.deskewedX < $1.deskewedX }
                    .map(\.block.text)
                    .joined(separator: " ")
            }
    }

    private func recognizeTextBlocks(
        from cgImage: CGImage,
        orientation: CGImagePropertyOrientation,
        aspectRatio: Double
    ) async throws -> [OCRTextBlock] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    let observations = request.results as? [VNRecognizedTextObservation] ?? []
                    let blocks: [OCRTextBlock] = observations.compactMap { obs in
                        guard let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                              !text.isEmpty else {
                            return nil
                        }
                        let dx = Double(obs.topRight.x - obs.topLeft.x) * aspectRatio
                        let dy = Double(obs.topRight.y - obs.topLeft.y)
                        let angle: Double?
                        if obs.boundingBox.width >= 0.06, dx > 0.01 {
                            let computed = atan2(dy, dx)
                            angle = abs(computed) <= (.pi / 7.2) ? computed : nil
                        } else {
                            angle = nil
                        }
                        return OCRTextBlock(text: text, boundingBox: obs.boundingBox, baselineAngle: angle)
                    }
                    continuation.resume(returning: blocks)
                }
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["id-ID", "en-US"]
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func orientedAspectRatio(for cgImage: CGImage, orientation: CGImagePropertyOrientation) -> Double {
        let rawWidth = Double(cgImage.width)
        let rawHeight = Double(cgImage.height)
        guard rawWidth > 0, rawHeight > 0 else { return 1.0 }
        switch orientation {
        case .left, .right, .leftMirrored, .rightMirrored:
            return rawHeight / rawWidth
        default:
            return rawWidth / rawHeight
        }
    }

    private static func cgImageOrientation(from uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch uiOrientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }

    private func detectWalletHint(from text: String) -> String? {
        let lower = text.lowercased()
        let walletKeywords: [(keyword: String, label: String)] = [
            ("mybca", "BCA"),
            ("m-bca", "BCA"),
            ("bca", "BCA"),
            ("livin", "Mandiri"),
            ("mandiri", "Mandiri"),
            ("brimo", "BRI"),
            ("bri", "BRI"),
            ("bni", "BNI"),
            ("bsi", "BSI"),
            ("cimb", "CIMB"),
            ("jago", "Jago"),
            ("seabank", "SeaBank"),
            ("gopay", "GoPay"),
            ("ovo", "OVO"),
            ("dana", "DANA"),
            ("shopeepay", "ShopeePay"),
            ("linkaja", "LinkAja"),
            ("qris", "QRIS")
        ]

        for entry in walletKeywords {
            let pattern = "\\b\(NSRegularExpression.escapedPattern(for: entry.keyword))\\b"
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)) != nil {
                return entry.label
            }
        }
        return nil
    }

    private func detectCategoryHint(from text: String, merchant: String, type: TransactionType) -> String? {
        if type == .income {
            let lower = text.lowercased()
            if lower.contains("gaji") || lower.contains("payroll") || lower.contains("salary") {
                return "Gaji"
            }
            if lower.contains("bonus") || lower.contains("komisi") || lower.contains("cashback") {
                return "Bonus & Komisi"
            }
            return nil
        }

        let combined = "\(merchant)\n\(text)".lowercased()
        let rules: [(category: String, keywords: [String])] = [
            ("Belanja Harian", ["indomaret", "alfamart", "alfamidi", "superindo", "hypermart", "transmart", "ranch market", "hero", "tokopedia", "shopee", "blibli", "lazada", "minimarket", "supermarket"]),
            ("Transportasi", ["grab", "gojek", "goride", "gocar", "bluebird", "pertamina", "shell", "bp-akr", "spbu", "bensin", "bbm", "kai", "commuter", "mrt", "transjakarta", "parkir", "tol", "e-toll"]),
            ("Tagihan & Utilitas", ["pln", "token listrik", "listrik", "pdam", "indihome", "biznet", "first media", "telkomsel", "indosat", "xl axiata", "tri", "by.u", "bpjs", "internet", "pascabayar"]),
            ("Makan & Minum", ["kopi", "coffee", "starbucks", "fore", "kenangan", "janji jiwa", "kfc", "mcdonald", "mcd", "hokben", "solaria", "marugame", "bakmi", "sate", "padang", "warteg", "warung", "resto", "restaurant", "cafe", "bar", "latte", "tea", "chocolate", "bakery", "roti", "gofood", "grabfood", "shopeefood"]),
            ("Kesehatan", ["apotek", "kimia farma", "guardian", "watsons", "halodoc", "rumah sakit", "klinik", "dokter", "farmasi", "laboratorium"]),
            ("Hiburan", ["xxi", "cgv", "cinepolis", "netflix", "spotify", "youtube", "disney", "steam", "playstation", "nintendo", "karaoke", "tiket.com"])
        ]

        for rule in rules {
            if rule.keywords.contains(where: { combined.contains($0) }) {
                return rule.category
            }
        }
        return nil
    }

    private func extractCharge(from lines: [String], keywords: [String], sumAll: Bool = false) -> Double? {
        let amountPattern = #"(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{3,9}(?:[.,]\d{1,2}|,-)?)"#
        let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive])
        let zeroRegex = try? NSRegularExpression(
            pattern: #"(?:(?:rp|idr)\.?\s*)?0(?:[.,]0{1,2}|,-)?\s*$"#,
            options: [.caseInsensitive]
        )
        let nextLineStopKeywords = [
            "total", "subtotal", "sub total", "grand total", "bayar", "tunai", "cash",
            "kembalian", "change", "pajak", "ppn", "pb1", "pb 1", "service", "diskon",
            "discount", "pembayaran"
        ]

        var accumulated: Double = 0
        var matchedAny = false

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            guard keywords.contains(where: { lower.contains($0) }) else { continue }
            if let value = firstValidAmount(in: trimmed, regex: regex), value >= 100 && value <= 50_000_000 {
                if !sumAll { return value }
                accumulated += value
                matchedAny = true
                continue
            }
            if zeroRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                if !sumAll { return nil }
                continue
            }
            if index + 1 < lines.count {
                let nextLine = lines[index + 1]
                let nextLower = nextLine.lowercased()
                if !nextLineStopKeywords.contains(where: { nextLower.contains($0) }),
                   let nextValue = firstValidAmount(in: nextLine, regex: regex),
                   nextValue >= 100 && nextValue <= 50_000_000 {
                    if !sumAll { return nextValue }
                    accumulated += nextValue
                    matchedAny = true
                }
            }
        }
        return matchedAny ? accumulated : nil
    }

    private func extractLineItems(from lines: [String]) -> [ParsedReceiptLineItem] {
        let skipKeywords = [
            "total", "subtotal", "sub total", "grand total", "bayar", "dibayar", "tunai", "cash",
            "kembalian", "change", "pb1", "pb 1", "ppn", "pajak", "tax", "vat", "service",
            "layanan", "diskon", "discount", "potongan", "voucher", "hemat", "promo", "disc ", "disc.",
            "ongkos kirim", "ongkir", "delivery", "pengiriman", "kemasan", "packaging",
            "qris", "debit", "kredit", "berhasil", "admin", "biaya", "telp", "phone", "fax",
            "p:", "jl.", "jalan", "tower", "blok", "table", "meja", "serve by", "kasir",
            "cashier", "customer", "pelayan", "pelanggan", "tamu", "jenis pesan", "printed",
            "pre-settlement", "settlement", "invoice", "receipt", "bill", "time", "tanggal",
            "rounding", "pembulatan", "dpp", "net"
        ]
        let dateOrTimeRegex = try? NSRegularExpression(pattern: #"\b\d{1,2}[/\-]\d{1,2}[/\-]20\d{2}\b|\b\d{1,2}:\d{2}(?::\d{2})?\b|\b\d{1,2}\.\d{2}\.\d{2}\b"#)
        let negativePriceRegex = try? NSRegularExpression(
            pattern: #"(?:-\s*(?:(?:rp|idr)\.?\s*)?\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2}|,-)?|\(\s*(?:(?:rp|idr)\.?\s*)?\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2}|,-)?\s*\))\s*$"#,
            options: [.caseInsensitive]
        )
        let itemRegex = try? NSRegularExpression(
            pattern: #"^(.+?)\s+((?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{3,9}(?:[.,]\d{1,2}|,-)?)$"#,
            options: [.caseInsensitive]
        )
        // Matches 2-line minimarket/POS quantity & price lines like "2  18.500  37.000", "2 x 18.500 37.000", "3 PCS @ 12.000 Rp 36.000"
        let qtyPriceLineRegex = try? NSRegularExpression(
            pattern: #"^(\d{1,2})\s*(?:pcs|pc|x|×|@)?\s*(?:[x×@]\s*)?(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{3,9})\s+((?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{3,9}(?:[.,]\d{1,2}|,-)?)$"#,
            options: [.caseInsensitive]
        )

        var items: [ParsedReceiptLineItem] = []
        var consumedIndices: Set<Int> = []

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            guard !skipKeywords.contains(where: { lower.contains($0) }) else { continue }
            if dateOrTimeRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                continue
            }
            if negativePriceRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil {
                continue
            }

            // Check 2-line item format: previous line is the item name, current line is "qty unitPrice lineTotal"
            if let qtyMatch = qtyPriceLineRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
               let qtyRange = Range(qtyMatch.range(at: 1), in: trimmed),
               let totalRange = Range(qtyMatch.range(at: 4), in: trimmed),
               index > 0, !consumedIndices.contains(index - 1) {
                let prevTrimmed = lines[index - 1].trimmingCharacters(in: .whitespacesAndNewlines)
                let prevLower = prevTrimmed.lowercased()
                let prevValid = prevTrimmed.count >= 2
                    && prevTrimmed.rangeOfCharacter(from: .letters) != nil
                    && !skipKeywords.contains(where: { prevLower.contains($0) })
                    && dateOrTimeRegex?.firstMatch(in: prevTrimmed, range: NSRange(prevTrimmed.startIndex..., in: prevTrimmed)) == nil
                if prevValid,
                   let qty = Int(trimmed[qtyRange]), qty >= 1,
                   let total = CurrencyFormatter.parseIDR(String(trimmed[totalRange])),
                   total >= 100 && total <= 50_000_000 {
                    let formattedName = qty > 1 ? "\(qty)x \(prevTrimmed)" : prevTrimmed
                    items.append(ParsedReceiptLineItem(name: formattedName, amount: total))
                    consumedIndices.insert(index - 1)
                    consumedIndices.insert(index)
                    continue
                }
            }

            guard let match = itemRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
                  let nameRange = Range(match.range(at: 1), in: trimmed),
                  let priceRange = Range(match.range(at: 3), in: trimmed) else {
                continue
            }

            let hasCurrencyPrefix = match.range(at: 2).location != NSNotFound
            let rawPrice = String(trimmed[priceRange])
            let hasSeparator = rawPrice.contains(".") || rawPrice.contains(",")
            let minPrice: Double = (hasCurrencyPrefix || hasSeparator) ? 100 : 1_000
            guard let price = CurrencyFormatter.parseIDR(rawPrice), price >= minPrice && price <= 50_000_000 else {
                continue
            }
            // Reject phone/reference numbers without separator or currency prefix that do not look like IDR prices
            if !hasSeparator && !hasCurrencyPrefix && Int(price) % 50 != 0 {
                continue
            }

            let rawName = String(trimmed[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanedName = normalizeItemName(rawName)
            guard cleanedName.count >= 2, cleanedName.rangeOfCharacter(from: .letters) != nil else { continue }

            items.append(ParsedReceiptLineItem(name: cleanedName, amount: price))
            consumedIndices.insert(index)
        }
        return items
    }

    private func normalizeItemName(_ raw: String) -> String {
        var working = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var detectedQty: Int?

        // Handle inline trailing "2 x 25.000" or "3 @ 4.000"
        if let inlineQtyPriceRegex = try? NSRegularExpression(
            pattern: #"^(.+?)\s+(\d{1,2})\s*[x×@]\s*(?:(?:rp|idr)\.?\s*)?\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?$"#,
            options: [.caseInsensitive]
        ),
           let match = inlineQtyPriceRegex.firstMatch(in: working, range: NSRange(working.startIndex..., in: working)),
           let nameRange = Range(match.range(at: 1), in: working),
           let qtyRange = Range(match.range(at: 2), in: working),
           let qty = Int(working[qtyRange]), qty >= 1 {
            working = String(working[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            detectedQty = qty
        } else if let trailingUnitPriceRegex = try? NSRegularExpression(
            pattern: #"^(.+?)\s+(?:@\s*)?(?:(?:rp|idr)\.?\s*)?\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?$"#,
            options: [.caseInsensitive]
        ),
                  let match = trailingUnitPriceRegex.firstMatch(in: working, range: NSRange(working.startIndex..., in: working)),
                  let nameRange = Range(match.range(at: 1), in: working) {
            working = String(working[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if let regex = try? NSRegularExpression(pattern: #"^(\d{1,2})\s*[xX]?\s+(.+)$"#),
           let match = regex.firstMatch(in: working, range: NSRange(working.startIndex..., in: working)),
           let qtyRange = Range(match.range(at: 1), in: working),
           let titleRange = Range(match.range(at: 2), in: working) {
            let qty = Int(working[qtyRange]) ?? 1
            let title = String(working[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            return qty > 1 ? "\(qty)x \(title)" : title
        }

        if let qty = detectedQty, qty > 1 {
            return "\(qty)x \(working)"
        }
        return working
    }

    private func extractAmount(from lines: [String]) -> Double? {
        let priorityKeywords = [
            "grand total",
            "total bayar",
            "total pembayaran",
            "total transaksi",
            "total tagihan",
            "total belanja",
            "harga jual",
            "nominal transfer",
            "jumlah transfer",
            "total",
            "jumlah",
            "nominal"
        ]

        let amountPattern = #"(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{4,12}(?:[.,]\d{1,2}|,-)?)"#
        let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive])

        let hasChangeLine = lines.contains { line in
            let lower = line.lowercased()
            return lower.contains("kembalian") || lower.contains("change")
        }

        let standaloneTotal: Double? = {
            for (index, line) in lines.enumerated() {
                let lower = line.lowercased()
                guard lower.contains("total"),
                      !lower.contains("subtotal"),
                      !lower.contains("sub total"),
                      !lower.contains("total bayar"),
                      !lower.contains("total pembayaran"),
                      !lower.contains("total item"),
                      !lower.contains("total qty") else { continue }
                if let value = firstValidAmount(in: line, regex: regex) {
                    return value
                }
                if index + 1 < lines.count,
                   let nextValue = firstValidAmount(in: lines[index + 1], regex: regex) {
                    return nextValue
                }
            }
            return nil
        }()

        for keyword in priorityKeywords {
            for (index, line) in lines.enumerated() {
                let lower = line.lowercased()
                guard lower.contains(keyword) else { continue }
                if (lower.contains("subtotal") || lower.contains("sub total")) && keyword == "total" { continue }

                let candidate: Double?
                if let value = firstValidAmount(in: line, regex: regex) {
                    candidate = value
                } else if index + 1 < lines.count,
                          let nextValue = firstValidAmount(in: lines[index + 1], regex: regex) {
                    candidate = nextValue
                } else {
                    candidate = nil
                }

                if let candidate {
                    if keyword == "total bayar", hasChangeLine,
                       let standaloneTotal, standaloneTotal < candidate {
                        return standaloneTotal
                    }
                    return candidate
                }
            }
        }

        let excludedFallbackKeywords = ["tunai", "cash", "kembalian", "kembali", "change", "saldo", "sisa saldo"]
        let currencyPattern = #"(?:rp|idr)\.?\s*(\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2}|,-)?|\d{3,12})"#
        let currencyRegex = try? NSRegularExpression(pattern: currencyPattern, options: [.caseInsensitive])
        var currencyCandidates: [Double] = []

        for line in lines {
            let lower = line.lowercased()
            if excludedFallbackKeywords.contains(where: { lower.contains($0) }) { continue }
            if let matches = currencyRegex?.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
                for match in matches {
                    if let range = Range(match.range(at: 1), in: line),
                       let parsed = CurrencyFormatter.parseIDR(String(line[range])),
                       parsed >= 100 && parsed <= 10_000_000_000 {
                        currencyCandidates.append(parsed)
                    }
                }
            }
        }

        if let maxCurrency = currencyCandidates.max() {
            return maxCurrency
        }

        var fallbackCandidates: [Double] = []
        for line in lines {
            let lower = line.lowercased()
            if excludedFallbackKeywords.contains(where: { lower.contains($0) }) { continue }
            if let value = firstValidAmount(in: line, regex: regex), value >= 500 && value <= 1_000_000_000 {
                fallbackCandidates.append(value)
            }
        }
        return fallbackCandidates.max()
    }

    private func firstValidAmount(in line: String, regex: NSRegularExpression?) -> Double? {
        guard let regex else { return nil }
        let matches = regex.matches(in: line, range: NSRange(line.startIndex..., in: line))
        var candidates: [Double] = []
        for match in matches {
            if let range = Range(match.range(at: 1), in: line),
               let parsed = CurrencyFormatter.parseIDR(String(line[range])),
               parsed >= 100 && parsed <= 10_000_000_000 {
                candidates.append(parsed)
            }
        }
        return candidates.last
    }

    private func extractDate(from text: String) -> Date? {
        let timeString = extractTime(from: text)

        let numericPatterns = [
            (#"\b(\d{1,2})[/\-](\d{1,2})[/\-](20\d{2})\b"#, "dd/MM/yyyy"),
            (#"\b(20\d{2})[/\-](\d{1,2})[/\-](\d{1,2})\b"#, "yyyy/MM/dd")
        ]

        for (pattern, format) in numericPatterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let fullRange = Range(match.range, in: text) {
                let raw = String(text[fullRange]).replacingOccurrences(of: "-", with: "/")
                if let parsed = parseDateString(raw, format: format, time: timeString) {
                    return parsed
                }
            }
        }

        let monthPattern = #"\b(\d{1,2})\s+(Jan(?:uari)?|Feb(?:ruari)?|Mar(?:et)?|Apr(?:il)?|Mei|May|Jun(?:i)?|Jul(?:i)?|Agu(?:stus)?|Ags|Aug(?:ust)?|Sep(?:tember)?|Okt(?:ober)?|Oct(?:ober)?|Nov(?:ember)?|Des(?:ember)?|Dec(?:ember)?)\s+(20\d{2})\b"#
        if let regex = try? NSRegularExpression(pattern: monthPattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let dayRange = Range(match.range(at: 1), in: text),
           let monthRange = Range(match.range(at: 2), in: text),
           let yearRange = Range(match.range(at: 3), in: text) {
            let day = Int(text[dayRange]) ?? 1
            let year = Int(text[yearRange]) ?? Calendar.current.component(.year, from: .now)
            let monthToken = String(text[monthRange]).lowercased().prefix(3)
            let monthMap: [Substring: Int] = [
                "jan": 1, "feb": 2, "mar": 3, "apr": 4,
                "mei": 5, "may": 5, "jun": 6, "jul": 7,
                "agu": 8, "ags": 8, "aug": 8, "sep": 9,
                "okt": 10, "oct": 10, "nov": 11, "des": 12, "dec": 12
            ]
            if let month = monthMap[monthToken] {
                var comps = DateComponents()
                comps.year = year
                comps.month = month
                comps.day = day
                if let time = timeString {
                    comps.hour = time.hour
                    comps.minute = time.minute
                }
                if let date = Calendar.current.date(from: comps) {
                    return date
                }
            }
        }

        return nil
    }

    private func extractTime(from text: String) -> (hour: Int, minute: Int)? {
        let pattern = #"\b([01]?\d|2[0-3])[:.]([0-5]\d)(?:[:.][0-5]\d)?\s*(?:WIB|WITA|WIT)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let hourRange = Range(match.range(at: 1), in: text),
              let minRange = Range(match.range(at: 2), in: text),
              let hour = Int(text[hourRange]),
              let minute = Int(text[minRange]) else {
            return nil
        }
        return (hour, minute)
    }

    private func parseDateString(_ raw: String, format: String, time: (hour: Int, minute: Int)?) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = format
        guard let base = formatter.date(from: raw) else { return nil }
        guard let time else { return base }
        return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: base) ?? base
    }

    private func detectTransactionType(from text: String) -> TransactionType {
        let lower = text.lowercased()
        let incomeKeywords = [
            "uang masuk",
            "diterima",
            "dana masuk",
            "transfer masuk",
            "kredit masuk",
            "masuk ke rekening",
            "berhasil diterima",
            "cashback masuk",
            "refund berhasil"
        ]
        if incomeKeywords.contains(where: { lower.contains($0) }) {
            return .income
        }
        return .expense
    }

    private func extractMerchant(from lines: [String]) -> String {
        let labelPrefixes = [
            "nama merchant",
            "merchant",
            "kepada",
            "penerima",
            "tujuan",
            "pengirim",
            "dari:",
            "toko",
            "ke:"
        ]

        for (index, line) in lines.enumerated() {
            let lower = line.lowercased()
            for prefix in labelPrefixes {
                if lower.hasPrefix(prefix) || lower.contains("\(prefix):") {
                    let stripped = line.replacingOccurrences(of: prefix, with: "", options: .caseInsensitive)
                        .replacingOccurrences(of: ":", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if stripped.count >= 2 {
                        return stripped
                    }
                    if index + 1 < lines.count {
                        let next = lines[index + 1].trimmingCharacters(in: .whitespacesAndNewlines)
                        if next.count >= 2 {
                            return next
                        }
                    }
                }
            }
        }

        let ignoredHeaders = [
            "transaksi berhasil",
            "pembayaran berhasil",
            "transfer berhasil",
            "berhasil",
            "struk",
            "bukti transaksi",
            "rincian transaksi",
            "detail transaksi",
            "qris",
            "rp",
            "idr"
        ]

        for line in lines.prefix(6) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            let hasLetters = trimmed.rangeOfCharacter(from: .letters) != nil
            guard trimmed.count >= 3, trimmed.count <= 48, hasLetters else { continue }
            if ignoredHeaders.contains(where: { lower == $0 || lower.hasPrefix($0 + " ") }) { continue }
            if lower.contains("wib") || lower.contains("wita") || lower.contains("wit") { continue }
            return trimmed
        }

        return ""
    }
}
