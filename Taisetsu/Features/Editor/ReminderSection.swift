import SwiftUI
import TaisetsuCore

struct ReminderSection: View {
    @Environment(\.locale) private var locale
    @Bindable var viewModel: AnniversaryEditorViewModel
    @State private var sameDayTime = Self.defaultSameDayTime
    @State private var isShowingSameDayTime = false

    var body: some View {
        Section("Reminders") {
            ForEach(viewModel.draft.reminders) { reminder in
                Text(label(for: reminder))
            }
            .onDelete(perform: viewModel.removeReminders)
            Menu("Add Reminder", systemImage: "bell.badge") {
                Button {
                    isShowingSameDayTime = true
                } label: {
                    Label("On Event Day", systemImage: "clock")
                }
                .disabled(viewModel.draft.reminders.contains { $0.timeOfDayMinutes != nil })

                Button("At Event Time") {
                    viewModel.addReminder(offsetMinutes: 0)
                }
                .disabled(!viewModel.canAddEventTimeReminder)
                Button("1 Hour Before") { viewModel.addReminder(offsetMinutes: -60) }
                Button("1 Day Before") { viewModel.addReminder(offsetMinutes: -1_440) }
                Button("1 Week Before") { viewModel.addReminder(offsetMinutes: -10_080) }
            }
            .accessibilityIdentifier("add-reminder")
        }
        .sheet(isPresented: $isShowingSameDayTime) {
            NavigationStack {
                Form {
                    DatePicker(
                        "On Event Day",
                        selection: $sameDayTime,
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.wheel)
                }
                .navigationTitle("On Event Day")
                .navigationBarTitleDisplayMode(.inline)
                .taisetsuCompactSheetToolbar()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", systemImage: "xmark") { isShowingSameDayTime = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") {
                            viewModel.addReminder(
                                offsetMinutes: 0,
                                timeOfDayMinutes: timeMinutes(from: sameDayTime)
                            )
                            isShowingSameDayTime = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    private func label(for reminder: ReminderSpec) -> String {
        guard let minutes = reminder.timeOfDayMinutes else {
            return AnniversaryFormatters.reminderOffset(reminder.offsetMinutes, locale: locale)
        }
        let time = sameDayDate(minutes: minutes).formatted(
            .dateTime.hour().minute().locale(locale)
        )
        return "\(AppLocalization.string("On Event Day", locale: locale)) · \(time)"
    }

    private func sameDayDate(minutes: Int) -> Date {
        Calendar.current.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: .now
        ) ?? .now
    }

    private func timeMinutes(from date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 9) * 60 + (components.minute ?? 0)
    }

    private static var defaultSameDayTime: Date {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
    }
}
