import Charts
import SwiftUI

struct HistoryView: View {
    @ObservedObject var store: ExpenseStore
    @Environment(\.dismiss) private var dismiss

    private var days: [(day: Date, expenses: [Expense])] {
        Dictionary(grouping: store.expenses) { Calendar.current.startOfDay(for: $0.date) }
            .map { (day: $0.key, expenses: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.expenses.isEmpty {
                    SpendingChart(expenses: store.expenses)
                        .listRowBackground(Color.surface)
                }
                ForEach(days, id: \.day) { day, expenses in
                    Section {
                        ForEach(expenses) { expense in
                            NavigationLink(value: expense) { row(expense) }
                        }
                        .onDelete { store.delete(Set($0.map { expenses[$0].id })) }
                        .listRowBackground(Color.surface)
                    } header: {
                        HStack {
                            Text(day.formatted(.dateTime.weekday().day().month()))
                            Spacer()
                            Text(money(expenses.reduce(0) { $0 + $1.amount }))
                        }
                        .foregroundStyle(Color.wisteria)
                    }
                }
            }
            .themedList()
            .overlay {
                if store.expenses.isEmpty {
                    ContentUnavailableView("No spending yet", systemImage: "tray",
                                           description: Text("Amounts you save will show up here."))
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Expense.self) { EditView(store: store, expense: $0) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(_ expense: Expense) -> some View {
        HStack(spacing: 12) {
            Image(systemName: expense.tag.map(Expense.symbol) ?? "questionmark")
                .foregroundStyle(Color.wisteria)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.tag ?? "No tag")
                    .opacity(expense.tag == nil ? 0.7 : 1)
                Text(expense.date.formatted(date: .omitted, time: .shortened))
                    .font(.footnote)
                    .opacity(0.7)
            }
            Spacer()
            Text(money(expense.amount))
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

struct EditView: View {
    @ObservedObject var store: ExpenseStore
    @State var expense: Expense
    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(store: ExpenseStore, expense: Expense) {
        self.store = store
        _expense = State(initialValue: expense)
        _text = State(initialValue: expense.amount == expense.amount.rounded()
            ? String(format: "%.0f", expense.amount) : String(expense.amount))
    }

    var body: some View {
        Form {
            Group {
                LabeledContent("Amount (₹)") {
                    TextField("0", text: $text)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Picker("Tag", selection: $expense.tag) {
                    Text("None").tag(String?.none)
                    ForEach(expense.tagChoices, id: \.self) { Text($0).tag(Optional($0)) }
                }
                DatePicker("When", selection: $expense.date, in: ...Date())
                Button("Delete", role: .destructive) {
                    store.delete([expense.id])
                    dismiss()
                }
                .foregroundStyle(.red)
            }
            .listRowBackground(Color.surface)
        }
        .themedList()
        .navigationTitle("Edit spend")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    guard let amount = parseAmount(text) else { return }
                    expense.amount = amount
                    store.update(expense)
                    dismiss()
                }
                .disabled(parseAmount(text) == nil)
            }
        }
    }
}

struct SpendingChart: View {
    let expenses: [Expense]
    @State private var period = Period.week
    @State private var touched: Date?

    var body: some View {
        let bars = bars(expenses, period)
        let selected = touched.flatMap { date in bars.last { $0.date <= date } }
        let empty = bars.allSatisfy { $0.total == 0 }

        VStack(alignment: .leading, spacing: 12) {
            Picker("Period", selection: $period) {
                ForEach(Period.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 2) {
                Text(selected.map { label($0.date) } ?? caption)
                    .font(.footnote)
                    .foregroundStyle(Color.wisteria)
                Text(money(selected?.total ?? bars.reduce(0) { $0 + $1.total }))
                    .font(.title2.bold())
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)

            Chart(bars) { bar in
                BarMark(x: .value("Date", bar.date, unit: period.unit),
                        y: .value("Spent", bar.total))
                    .foregroundStyle(Color.wisteria)
                    .opacity(selected == nil || selected == bar ? 1 : 0.35)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                    .accessibilityLabel(label(bar.date))
                    .accessibilityValue(money(bar.total))
            }
            .chartXSelection(value: $touched)
            .chartXAxis {
                AxisMarks(values: .stride(by: period.unit, count: period == .month ? 7 : 1)) { _ in
                    AxisValueLabel(format: axisFormat, centered: period != .month)
                        .foregroundStyle(Color.beige.opacity(0.7))
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(Color.beige.opacity(0.12))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text("₹\(amount.formatted(.number.notation(.compactName)))")
                                .foregroundStyle(Color.beige.opacity(0.7))
                        }
                    }
                }
            }
            .frame(height: 180)
            .opacity(empty ? 0 : 1)
            .overlay {
                if empty { Text("No spending in this period").opacity(0.7) }
            }
        }
        .padding(.vertical, 8)
        .onChange(of: period) { touched = nil }
    }

    private var caption: String {
        switch period {
        case .week: "Last 7 days"
        case .month: "This month"
        case .year: "Last 12 months"
        }
    }

    private var axisFormat: Date.FormatStyle {
        switch period {
        case .week: .dateTime.weekday(.abbreviated)
        case .month: .dateTime.day()
        case .year: .dateTime.month(.narrow)
        }
    }

    private func label(_ date: Date) -> String {
        date.formatted(period == .year ? .dateTime.month(.wide).year() : .dateTime.weekday().day().month())
    }
}
