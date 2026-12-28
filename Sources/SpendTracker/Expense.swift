import Foundation

// Money, storage and export logic. Foundation only, so Tests/main.swift can check it without a phone.

struct Expense: Codable, Identifiable, Hashable {
    static let tags = ["Food", "Studies", "Misc", "Petrol"]

    static func symbol(for tag: String) -> String {
        switch tag {
        case "Food": "fork.knife"
        case "Studies": "book.fill"
        case "Misc": "square.grid.2x2.fill"
        case "Petrol": "fuelpump.fill"
        default: "tag.fill"  // Travel, Shopping and Other, from before these four
        }
    }

    /// The current tags, plus this spend's own if it is one we no longer offer
    var tagChoices: [String] {
        guard let tag, !Self.tags.contains(tag) else { return Self.tags }
        return Self.tags + [tag]
    }

    var id = UUID()
    var amount: Double
    var date = Date()
    var tag: String?  // optional, so spends saved before tags existed still load
}

func money(_ value: Double) -> String {
    value.formatted(.currency(code: "INR")
        .locale(Locale(identifier: "en_IN"))
        .precision(.fractionLength(value == value.rounded() ? 0 : 2)))
}

func parseAmount(_ text: String) -> Double? {
    guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value > 0, value.isFinite
    else { return nil }
    return value
}

/// Keeps what a decimal keypad can type; 9 characters is what fits on the card.
func cleanAmount(_ text: String) -> String {
    String(text.filter { "0123456789.,".contains($0) }.prefix(9))
}

func csv(_ expenses: [Expense], timeZone: TimeZone = .current) -> String {
    let style = Date.ISO8601FormatStyle(timeZone: timeZone)
        .year().month().day().dateTimeSeparator(.space).time(includingFractionalSeconds: false)
    let rows = expenses.sorted { $0.date < $1.date }
        .map { "\($0.date.formatted(style)),\($0.amount),\($0.tag ?? "")" }
    return (["Date,Amount (INR),Tag"] + rows).joined(separator: "\n") + "\n"
}

/// The spending file plus a second copy, so one damaged file cannot wipe the records.
struct ExpenseFile {
    let folder: URL
    var main: URL { folder.appending(path: "expenses.json") }
    var backup: URL { folder.appending(path: "expenses-backup.json") }

    func load() -> [Expense] {
        for url in [main, backup] {
            if let data = try? Data(contentsOf: url),
               let expenses = try? JSONDecoder().decode([Expense].self, from: data) {
                return expenses
            }
        }
        // Neither copy is readable: set them aside so the next save cannot overwrite them
        for url in [main, backup] {
            let name = "damaged-\(Int(Date().timeIntervalSince1970))-\(url.lastPathComponent)"
            try? FileManager.default.moveItem(at: url, to: folder.appending(path: name))
        }
        return []
    }

    func save(_ expenses: [Expense]) throws {
        let data = try JSONEncoder().encode(expenses)
        try data.write(to: main, options: .atomic)
        try data.write(to: backup, options: .atomic)
    }
}

// MARK: - Graph

enum Period: String, CaseIterable {
    case week = "Week", month = "Month", year = "Year"

    var unit: Calendar.Component { self == .year ? .month : .day }
}

struct Bar: Identifiable, Equatable {
    let date: Date
    let total: Double
    var id: Date { date }
}

/// Last 7 days, every day of this month, or the last 12 months, including the ones with no spending.
func bars(_ expenses: [Expense], _ period: Period, now: Date = Date(), calendar: Calendar = .current) -> [Bar] {
    func start(_ date: Date, _ unit: Calendar.Component) -> Date {
        calendar.dateInterval(of: unit, for: date)?.start ?? date
    }
    let totals = Dictionary(grouping: expenses) { start($0.date, period.unit) }
        .mapValues { $0.reduce(0) { $0 + $1.amount } }
    let (first, count) = switch period {
    case .week: (start(now, .day), -6...0)
    case .month: (start(now, .month), 0...(calendar.range(of: .day, in: .month, for: now)?.count ?? 31) - 1)
    case .year: (start(now, .month), -11...0)
    }
    return count.compactMap { calendar.date(byAdding: period.unit, value: $0, to: first) }
        .map { Bar(date: $0, total: totals[$0] ?? 0) }
}
