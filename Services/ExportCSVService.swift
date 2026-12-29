import Foundation

enum CSVDelimiter: String, CaseIterable, Identifiable {
    case comma = ","
    case semicolon = ";"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .comma: return "Koma (,) untuk Google Sheets / Numbers"
        case .semicolon: return "Titik Koma (;) untuk Excel Indonesia"
        }
    }
}

enum ExportPeriod: String, CaseIterable, Identifiable {
    case weekly = "Mingguan"
    case monthly = "Bulanan"
    case yearly = "Tahunan"
    case custom = "Rentang Kustom"

    var id: String { rawValue }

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

enum ExportCSVService {
    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        return formatter
    }()

    private static let fileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    static func generateCSVFile(
        transactions: [Transaction],
        range: ClosedRange<Date>,
        delimiter: CSVDelimiter
    ) throws -> URL {
        let sep = delimiter.rawValue
        let filtered = transactions
            .filter { range.contains($0.date) }
            .sorted { $0.date > $1.date }

        let analytical = filtered.filter { !$0.isAdjustment && $0.type != .transfer }
        let totalIncome = analytical.filter { $0.type == .income }.reduce(0.0) { $0 + $1.amount }
        let totalExpense = analytical.filter { $0.type == .expense }.reduce(0.0) { $0 + $1.amount }
        let netCashflow = totalIncome - totalExpense
        let savingsRate = totalIncome > 0 ? ((netCashflow / totalIncome) * 100.0) : 0.0

        var lines: [String] = []

        lines.append(row(["1. RINGKASAN EKSEKUTIF"], sep: sep))
        lines.append(row(["Periode", "\(dateTimeFormatter.string(from: range.lowerBound)) s/d \(dateTimeFormatter.string(from: range.upperBound))"], sep: sep))
        lines.append(row(["Total Pemasukan (IDR)", String(Int(totalIncome.rounded()))], sep: sep))
        lines.append(row(["Total Pengeluaran (IDR)", String(Int(totalExpense.rounded()))], sep: sep))
        lines.append(row(["Arus Kas Bersih (IDR)", String(Int(netCashflow.rounded()))], sep: sep))
        lines.append(row(["Savings Rate (%)", String(format: "%.1f", savingsRate)], sep: sep))
        lines.append(row(["Jumlah Transaksi", String(filtered.count)], sep: sep))
        lines.append("")

        lines.append(row(["2. REKAP PER KATEGORI"], sep: sep))
        lines.append(row(["Kategori", "Tipe", "Jumlah Transaksi", "Total (IDR)", "Persentase (%)"], sep: sep))

        struct CategoryKey: Hashable {
            let name: String
            let type: String
        }

        let grouped = Dictionary(grouping: analytical) { tx in
            CategoryKey(name: tx.category?.name ?? "Tanpa Kategori", type: tx.type.rawValue)
        }
        let sortedGroups = grouped.sorted { lhs, rhs in
            lhs.value.reduce(0) { $0 + $1.amount } > rhs.value.reduce(0) { $0 + $1.amount }
        }

        for (key, txs) in sortedGroups {
            let sum = txs.reduce(0.0) { $0 + $1.amount }
            let base = key.type == TransactionType.income.rawValue ? totalIncome : totalExpense
            let pct = base > 0 ? (sum / base) * 100.0 : 0.0
            lines.append(row([
                key.name,
                key.type,
                String(txs.count),
                String(Int(sum.rounded())),
                String(format: "%.1f", pct)
            ], sep: sep))
        }
        lines.append("")

        lines.append(row(["3. RINCIAN TRANSAKSI LENGKAP"], sep: sep))
        lines.append(row(["Tanggal", "Tipe", "Kategori", "Dompet Asal", "Dompet Tujuan", "Nominal (IDR)", "Catatan", "Penyesuaian"], sep: sep))

        for tx in filtered {
            lines.append(row([
                dateTimeFormatter.string(from: tx.date),
                tx.type.rawValue,
                tx.category?.name ?? "-",
                tx.wallet?.name ?? "-",
                tx.destinationWallet?.name ?? "-",
                String(Int(tx.amount.rounded())),
                tx.note,
                tx.isAdjustment ? "Ya" : "Tidak"
            ], sep: sep))
        }

        let bom = "\u{FEFF}"
        let content = bom + lines.joined(separator: "\r\n")
        let filename = "Keping_Laporan_\(fileDateFormatter.string(from: range.lowerBound))_\(fileDateFormatter.string(from: range.upperBound)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func row(_ fields: [String], sep: String) -> String {
        fields.map { escape($0, sep: sep) }.joined(separator: sep)
    }

    private static func escape(_ value: String, sep: String) -> String {
        let needsQuotes = value.contains(sep) || value.contains("\"") || value.contains("\n") || value.contains("\r")
        guard needsQuotes else { return value }
        let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(doubled)\""
    }
}
