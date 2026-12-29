import Foundation
import UIKit
import Vision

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

        let lines = try await recognizeTextLines(from: cgImage)
        guard !lines.isEmpty else {
            throw ReceiptParserError.noTextDetected
        }

        return parseLines(lines)
    }

    func parseLines(_ lines: [String]) -> ParsedReceiptData {
        let rawText = lines.joined(separator: "\n")
        let amount = extractAmount(from: lines)
        let date = extractDate(from: rawText)
        let type = detectTransactionType(from: rawText)
        let merchant = extractMerchant(from: lines)
        let walletHint = detectWalletHint(from: rawText)
        let categoryHint = detectCategoryHint(from: rawText, merchant: merchant, type: type)
        let taxAmount = extractCharge(from: lines, keywords: ["pb1", "ppn", "pajak", "tax", "vat"])
        let serviceAmount = extractCharge(from: lines, keywords: ["service charge", "service", "layanan", "biaya layanan"])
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
            serviceChargeAmount: serviceAmount
        )
    }

    private func recognizeTextLines(from cgImage: CGImage) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    let observations = request.results as? [VNRecognizedTextObservation] ?? []
                    let lines = observations.compactMap { $0.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    continuation.resume(returning: lines)
                }
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["id-ID", "en-US"]
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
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
            ("Makan & Minum", ["kopi", "coffee", "starbucks", "fore", "kenangan", "janji jiwa", "kfc", "mcdonald", "mcd", "hokben", "solaria", "marugame", "bakmi", "sate", "padang", "warteg", "warung", "resto", "restaurant", "cafe", "bakery", "roti", "gofood", "grabfood", "shopeefood"]),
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

    private func extractCharge(from lines: [String], keywords: [String]) -> Double? {
        let amountPattern = #"(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{3,9}(?:[.,]\d{1,2}|,-)?)"#
        let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive])

        for (index, line) in lines.enumerated() {
            let lower = line.lowercased()
            guard keywords.contains(where: { lower.contains($0) }) else { continue }
            if let value = firstValidAmount(in: line, regex: regex), value >= 100 && value <= 50_000_000 {
                return value
            }
            if index + 1 < lines.count,
               let nextValue = firstValidAmount(in: lines[index + 1], regex: regex),
               nextValue >= 100 && nextValue <= 50_000_000 {
                return nextValue
            }
        }
        return nil
    }

    private func extractLineItems(from lines: [String]) -> [ParsedReceiptLineItem] {
        let skipKeywords = [
            "total", "subtotal", "sub total", "grand total", "bayar", "tunai", "cash",
            "kembalian", "change", "pb1", "ppn", "pajak", "tax", "service", "layanan",
            "diskon", "discount", "potongan", "voucher", "qris", "debit", "kredit",
            "berhasil", "admin", "biaya"
        ]
        let itemRegex = try? NSRegularExpression(
            pattern: #"^(.+?)\s+(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{4,9}(?:[.,]\d{1,2}|,-)?)$"#,
            options: [.caseInsensitive]
        )

        var items: [ParsedReceiptLineItem] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            guard !skipKeywords.contains(where: { lower.contains($0) }) else { continue }
            guard let match = itemRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
                  let nameRange = Range(match.range(at: 1), in: trimmed),
                  let priceRange = Range(match.range(at: 2), in: trimmed) else {
                continue
            }

            let name = String(trimmed[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.count >= 2, name.rangeOfCharacter(from: .letters) != nil else { continue }
            if let price = CurrencyFormatter.parseIDR(String(trimmed[priceRange])), price >= 1_000 && price <= 50_000_000 {
                items.append(ParsedReceiptLineItem(name: name, amount: price))
            }
        }
        return items
    }

    private func extractAmount(from lines: [String]) -> Double? {
        let priorityKeywords = [
            "grand total",
            "total bayar",
            "total pembayaran",
            "total transaksi",
            "total tagihan",
            "nominal transfer",
            "jumlah transfer",
            "total",
            "jumlah",
            "nominal"
        ]

        let amountPattern = #"(?:(?:rp|idr)\.?\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2}|,-)?|\d{4,12}(?:[.,]\d{1,2}|,-)?)"#
        let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive])

        for keyword in priorityKeywords {
            for (index, line) in lines.enumerated() {
                let lower = line.lowercased()
                guard lower.contains(keyword) else { continue }
                if lower.contains("subtotal") && keyword == "total" { continue }

                if let value = firstValidAmount(in: line, regex: regex) {
                    return value
                }
                if index + 1 < lines.count,
                   let nextValue = firstValidAmount(in: lines[index + 1], regex: regex) {
                    return nextValue
                }
            }
        }

        let currencyPattern = #"(?:rp|idr)\.?\s*(\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2}|,-)?|\d{3,12})"#
        let currencyRegex = try? NSRegularExpression(pattern: currencyPattern, options: [.caseInsensitive])
        var currencyCandidates: [Double] = []

        for line in lines {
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
            "merchant",
            "kepada",
            "penerima",
            "tujuan",
            "nama merchant",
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
