import SwiftUI

// MARK: - Store (local JSON files on the phone, no network)

@MainActor
final class ExpenseStore: ObservableObject {
    @Published private(set) var expenses: [Expense]
    @Published var saveFailed = false

    private let file = ExpenseFile(folder: .documentsDirectory)

    init() { expenses = file.load() }

    func add(_ expense: Expense) {
        expenses.append(expense)
        save()
    }

    func update(_ expense: Expense) {
        guard let index = expenses.firstIndex(where: { $0.id == expense.id }) else { return }
        expenses[index] = expense
        save()
    }

    func delete(_ ids: Set<UUID>) {
        expenses.removeAll { ids.contains($0.id) }
        save()
    }

    var todayTotal: Double { total(in: .day) }
    var monthTotal: Double { total(in: .month) }

    private func total(in period: Calendar.Component) -> Double {
        expenses.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: period) }
            .reduce(0) { $0 + $1.amount }
    }

    private func save() {
        do { try file.save(expenses) } catch { saveFailed = true }
    }
}

// MARK: - Style

extension Color {
    static let canvas = Color(red: 9 / 255, green: 12 / 255, blue: 2 / 255)         // #090C02
    static let surface = Color(red: 26 / 255, green: 29 / 255, blue: 18 / 255)      // #1A1D12
    static let beige = Color(red: 230 / 255, green: 238 / 255, blue: 214 / 255)     // #E6EED6
    static let paprika = Color(red: 238 / 255, green: 86 / 255, blue: 34 / 255)     // #EE5622
    static let wisteria = Color(red: 131 / 255, green: 144 / 255, blue: 250 / 255)  // #8390FA
}

extension View {
    // Liquid Glass on iOS 26+, a solid surface before that
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat = 32) -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular.tint(.surface), in: .rect(cornerRadius: cornerRadius))
        } else {
            self.background(Color.surface,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    /// The palette for a Form or List screen
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.canvas)
            .foregroundStyle(Color.beige)
            .tint(.wisteria)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Main screen

struct ContentView: View {
    @StateObject private var store = ExpenseStore()
    @AppStorage("monthlyBudget") private var budget = 5000.0
    @State private var text = ""
    @State private var tag: String?
    @State private var justSaved: Expense?
    @State private var showHistory = false
    @State private var showSettings = false
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var amount: Double? { parseAmount(text) }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                header
                VStack(spacing: 10) {
                    titleRow
                    amountField
                    budgetLine
                    quickAmounts
                    tagButtons
                    spendButton
                    HStack {
                        total("Today", store.todayTotal)
                        total("This month", store.monthTotal)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .glassCard()
            }
            .padding(.horizontal, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.never)
        .foregroundStyle(Color.beige)
        .background(Color.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { focused = true }
        // Every Back Tap should land on a clean, ready amount field
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { focused = true }
            if phase == .background { justSaved = nil }
        }
        .sheet(isPresented: $showHistory, onDismiss: { focused = true }) {
            HistoryView(store: store)
        }
        .sheet(isPresented: $showSettings, onDismiss: { focused = true }) {
            SettingsView(expenses: store.expenses)
        }
        .alert("Could not save", isPresented: $store.saveFailed) {
        } message: {
            Text("Your last change is not stored on the phone. Check that the phone has free space, then try again.")
        }
    }

    private var header: some View {
        HStack {
            iconButton("gearshape", "Settings") { showSettings = true }
            Spacer()
            Text("FINCER")
                .font(.subheadline.bold())
                .tracking(2)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            iconButton("clock.arrow.circlepath", "History") { showHistory = true }
        }
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button {
            justSaved = nil
            action()
        } label: {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }

    // The title changes role after a save, so the card never changes height

    private var titleRow: some View {
        HStack {
            if let justSaved {
                Text("\(money(justSaved.amount)) \(justSaved.tag.map { "for \($0) " } ?? "")recorded")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Button("Undo", action: undo)
                    .foregroundStyle(Color.wisteria)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            } else {
                Text("How much are you spending?")
            }
        }
        .font(.headline)
        .frame(minHeight: 44)
    }

    private var amountField: some View {
        // Sign and number are one Text, so they always line up and shrink together.
        // The real text field sits on top, invisible, to drive the keypad.
        Text("₹\(text.isEmpty ? "0" : text)")
            .font(.system(size: 64, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .opacity(text.isEmpty ? 0.4 : 1)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .accessibilityHidden(true)
            .overlay {
                TextField("", text: $text)
                    .keyboardType(.decimalPad)
                    .focused($focused)
                    .foregroundStyle(.clear)
                    .tint(.clear)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .accessibilityLabel("Amount in rupees")
            }
            .onChange(of: text) { _, new in
                let clean = cleanAmount(new)
                if clean != new { text = clean }
                if !clean.isEmpty { justSaved = nil }
            }
    }

    private var budgetLine: some View {
        let left = budget - store.monthTotal - (amount ?? 0)
        return Group {
            if left < 0 {
                Label("\(money(-left)) over budget", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.paprika)
            } else {
                Text("\(money(left)) left this month")
                    .foregroundStyle(Color.wisteria)
            }
        }
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var quickAmounts: some View {
        HStack(spacing: 8) {
            ForEach([20, 50, 100, 200], id: \.self) { value in
                chip("₹\(value)") { text = "\(value)" }
            }
        }
    }

    // Optional: tap to choose what the money is for, tap again to clear it
    private var tagButtons: some View {
        HStack(spacing: 8) {
            ForEach(Expense.tags, id: \.self) { name in
                let selected = tag == name
                Button { tag = selected ? nil : name } label: {
                    VStack(spacing: 4) {
                        Image(systemName: Expense.symbol(for: name))
                            .font(.body)
                            .frame(height: 20)
                        Text(name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(selected ? Color.canvas : Color.beige)
                    .background(selected ? Color.beige : Color.beige.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func chip(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.beige.opacity(0.1), in: Capsule())
        }
        .buttonStyle(PressableStyle())
    }

    private var spendButton: some View {
        Button(action: save) {
            Text("Spend")
                .font(.title3.bold())
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Color.paprika, in: Capsule())
                .foregroundStyle(Color.canvas)
        }
        .buttonStyle(PressableStyle())
        .disabled(amount == nil)
        .opacity(amount == nil ? 0.4 : 1)
    }

    private func total(_ label: String, _ value: Double) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(Color.wisteria)
            Text(money(value))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: value))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func save() {
        guard let amount else { return }
        let expense = Expense(amount: amount, tag: tag)
        text = ""
        tag = nil
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            store.add(expense)
            justSaved = expense
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityNotification.Announcement("\(money(amount)) recorded").post()
        focused = true
    }

    private func undo() {
        guard let justSaved else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            store.delete([justSaved.id])
            self.justSaved = nil
        }
    }
}

@main
struct SpendTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
