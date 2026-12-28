import SwiftUI
import UniformTypeIdentifiers
@preconcurrency import UserNotifications

struct SettingsView: View {
    let expenses: [Expense]
    @AppStorage("monthlyBudget") private var budget = 5000.0
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 21 * 60
    @State private var budgetText = ""
    @State private var exporting = false
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Amount (₹)") {
                        TextField("5000", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("Monthly budget").foregroundStyle(Color.wisteria)
                }
                .listRowBackground(Color.surface)

                Section {
                    Toggle("Remind me every evening", isOn: $reminderOn)
                    if reminderOn {
                        DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Reminder").foregroundStyle(Color.wisteria)
                }
                .listRowBackground(Color.surface)

                Section {
                    Button("Export spreadsheet") { exporting = true }
                        .foregroundStyle(Color.wisteria)
                        .disabled(expenses.isEmpty)
                } header: {
                    Text("Backup").foregroundStyle(Color.wisteria)
                } footer: {
                    Text("Saves every spend as a CSV file. Deleting FINCER deletes your spending, so export now and then.")
                        .foregroundStyle(Color.beige.opacity(0.7))
                }
                .listRowBackground(Color.surface)
            }
            .themedList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { budgetText = String(format: "%.0f", budget) }
        .onChange(of: budgetText) { _, new in
            if let value = parseAmount(new) { budget = value }
        }
        .task(id: "\(reminderOn) \(reminderMinutes)") { await updateReminder() }
        .fileExporter(isPresented: $exporting, document: CSVDocument(text: csv(expenses)),
                      contentType: .commaSeparatedText, defaultFilename: "FINCER spending") { result in
            if case .failure = result { problem = "The file could not be saved. Try another folder." }
        }
        .alert("Something went wrong", isPresented: Binding(get: { problem != nil },
                                                            set: { if !$0 { problem = nil } })) {
        } message: {
            Text(problem ?? "")
        }
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60,
                                  second: 0, of: Date()) ?? Date()
        } set: {
            let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
            reminderMinutes = (time.hour ?? 21) * 60 + (time.minute ?? 0)
        }
    }

    private func updateReminder() async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["evening"])
        guard reminderOn else { return }
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                problem = "Notifications are off for FINCER. Turn them on in Settings → Notifications → FINCER."
                reminderOn = false
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "Anything you forgot to log today?"
            content.sound = .default
            let time = DateComponents(hour: reminderMinutes / 60, minute: reminderMinutes % 60)
            try await center.add(UNNotificationRequest(
                identifier: "evening", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)))
        } catch {
            problem = "The reminder could not be set."
            reminderOn = false
        }
    }
}

struct CSVDocument: FileDocument {
    static let readableContentTypes = [UTType.commaSeparatedText]
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
