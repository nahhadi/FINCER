// Run in Ubuntu from the project folder:
// swiftc Sources/SpendTracker/Expense.swift Tests/main.swift -o /tmp/check && /tmp/check
import Foundation

let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let file = ExpenseFile(folder: folder)
func files() -> [String] { try! FileManager.default.contentsOfDirectory(atPath: folder.path) }

precondition(file.load().isEmpty)
precondition(files().isEmpty)

// A file written by the first version of the app: no tag, no backup copy
let old = #"[{"id":"6F1B2C3D-0000-4000-8000-000000000001","amount":250.5,"date":788000000}]"#
try Data(old.utf8).write(to: file.main)
var list = file.load()
precondition(list.count == 1 && list[0].amount == 250.5 && list[0].tag == nil)
precondition(list[0].date == Date(timeIntervalSinceReferenceDate: 788000000))

// Save, then lose the main file: the backup brings everything back
list[0].tag = "Food"
list.append(Expense(amount: 40))
try file.save(list)
precondition(file.load() == list)
try Data("broken".utf8).write(to: file.main)
precondition(file.load() == list)

// Spends tagged before the current four keep their tag, and can still be edited
precondition(Expense(amount: 1, tag: "Travel").tagChoices == Expense.tags + ["Travel"])
precondition(Expense(amount: 1, tag: "Food").tagChoices == Expense.tags)
precondition(Expense(amount: 1).tagChoices == Expense.tags)

// Both damaged: start empty but keep both files
try Data("broken".utf8).write(to: file.backup)
precondition(file.load().isEmpty)
precondition(files().filter { $0.hasPrefix("damaged-") }.count == 2)

precondition(parseAmount("12,5") == 12.5 && parseAmount("99.99") == 99.99)
for bad in ["", "0", ".", "1.2.3", "-5"] { precondition(parseAmount(bad) == nil, bad) }
precondition(cleanAmount("₹1a2.50") == "12.50" && cleanAmount("1234567890") == "123456789")

precondition(money(250) == "₹250", money(250))
precondition(money(120000) == "₹1,20,000", money(120000))
precondition(money(99.5) == "₹99.50", money(99.5))

let utc = TimeZone(identifier: "UTC")!
let text = csv([Expense(amount: 20, date: Date(timeIntervalSince1970: 86400)),
                Expense(amount: 5.5, date: Date(timeIntervalSince1970: 0), tag: "Food")], timeZone: utc)
precondition(text == "Date,Amount (INR),Tag\n1970-01-01 00:00:00,5.5,Food\n1970-01-02 00:00:00,20.0,\n", text)
// Graph: Feb 2028 is a leap month; India's clock is 5:30 ahead of UTC
var india = Calendar(identifier: .gregorian)
india.timeZone = TimeZone(identifier: "Asia/Kolkata")!
func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    india.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
let now = day(2028, 2, 3, 15)
let spends = [Expense(amount: 10, date: day(2028, 2, 3, 0, 5)), Expense(amount: 5, date: day(2028, 2, 3, 23, 55)),
              Expense(amount: 7, date: day(2028, 1, 28, 12)), Expense(amount: 99, date: day(2028, 1, 27, 23, 59)),
              Expense(amount: 3, date: day(2027, 3, 1)), Expense(amount: 1000, date: day(2027, 2, 28))]
let week = bars(spends, .week, now: now, calendar: india)
precondition(week.map(\.total) == [7, 0, 0, 0, 0, 0, 15] && week[0].date == day(2028, 1, 28))
let month = bars(spends, .month, now: now, calendar: india)
precondition(month.count == 29 && month[2].total == 15 && month.reduce(0) { $0 + $1.total } == 15)
let year = bars(spends, .year, now: now, calendar: india)
precondition(year.count == 12 && year[0] == Bar(date: day(2027, 3, 1), total: 3))
precondition(year[10].total == 106 && year[11].total == 15)

print("all checks passed")
