import SwiftUI
import TaisetsuCore

struct AnniversaryEditorView: View {
    private enum Field: Hashable {
        case name
        case notes
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale
    @FocusState private var focusedField: Field?
    @State private var viewModel: AnniversaryEditorViewModel
    @State private var showingDeleteConfirmation = false
    let onDeleted: () -> Void
    let onSaved: (AnniversaryRecord, Bool) -> Void

    init(
        repository: AnniversaryRepository,
        record: AnniversaryRecord? = nil,
        onDeleted: @escaping () -> Void = {},
        onSaved: @escaping (AnniversaryRecord, Bool) -> Void
    ) {
        _viewModel = State(initialValue: AnniversaryEditorViewModel(repository: repository, record: record))
        self.onDeleted = onDeleted
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let showsLivePreview =
                    horizontalSizeClass == .regular
                    && proxy.size.width >= TaisetsuAdaptiveLayout.sideBySideMinimumWidth
                // Keep editorForm at a constant structural slot (second child of HStack) so
                // opening or closing iPhone Duo slides the live preview in/out without rebuilding
                // the Form or dropping keyboard focus.
                HStack(spacing: 0) {
                    if showsLivePreview {
                        livePreviewPane
                            .frame(width: min(300, proxy.size.width * 0.4))
                        Divider()
                    }
                    editorForm
                }
            }
            .navigationTitle(
                viewModel.draft.id == nil
                    ? Text("New Important Day")
                    : Text("Edit Important Day")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedField = nil }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        focusedField = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        focusedField = nil
                        let isNew = viewModel.draft.id == nil
                        if viewModel.save() {
                            if let savedRecord = viewModel.savedRecord {
                                onSaved(savedRecord, isNew)
                            }
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("save-anniversary")
                }
            }
            .alert("Delete Important Day?", isPresented: $showingDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    if viewModel.delete() {
                        onDeleted()
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This important day will be permanently deleted. This cannot be undone.")
            }
            .task { viewModel.loadReferenceData() }
        }
        .presentationSizing(TaisetsuAdaptiveSheetSizing(horizontalSizeClass: horizontalSizeClass))
    }

    private var editorForm: some View {
        Form {
            Section("Basics") {
                TextField("Name", text: $viewModel.draft.title)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .notes }
                TextField("Notes", text: $viewModel.draft.notes, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($focusedField, equals: .notes)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
            }
            DateRuleSection(draft: $viewModel.draft)
            RecurrenceSection(draft: $viewModel.draft)
            ReminderSection(viewModel: viewModel)
            CategoryTagSection(viewModel: viewModel)
            Section("Display") {
                Toggle("Pin", isOn: $viewModel.draft.isPinned)
                Toggle("Show in Widgets", isOn: $viewModel.draft.isVisibleInWidget)
            }
            if let errorMessage = viewModel.errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            if viewModel.draft.id != nil {
                Section {
                    Button("Delete Important Day", systemImage: "trash", role: .destructive) {
                        focusedField = nil
                        showingDeleteConfirmation = true
                    }
                    .accessibilityIdentifier("delete-anniversary")
                }
            }
        }
        .accessibilityIdentifier("anniversary-editor-form")
        .taisetsuReadableForm(maxWidth: TaisetsuAdaptiveLayout.editorMaxWidth)
        .scrollDismissesKeyboard(.interactively)
    }

    private var livePreviewPane: some View {
        let selectedCategory = viewModel.categories.first { $0.id == viewModel.draft.categoryID }
        let accent = CategoryStyle.color(for: selectedCategory?.colorToken ?? "blue")
        let previewOccurrence = draftPreviewOccurrence
        let displayTitle =
            viewModel.draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AppLocalization.string("New Important Day", locale: locale)
            : viewModel.draft.title

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Preview")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label(
                            selectedCategory?.displayName()
                                ?? AppLocalization.string("No Category", locale: locale),
                            systemImage: selectedCategory?.symbolName ?? "calendar"
                        )
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())

                        Spacer()

                        if viewModel.draft.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption)
                                .accessibilityLabel("Pinned")
                        }
                    }

                    Text(displayTitle)
                        .font(.title3.bold())
                        .lineLimit(2)

                    if let previewOccurrence {
                        Text(
                            AnniversaryFormatters.relative(
                                previewOccurrence,
                                mode: viewModel.draft.displayMode,
                                locale: locale
                            )
                        )
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.7)
                        .contentTransition(.numericText())

                        if let date = previewOccurrence.next ?? previewOccurrence.previous {
                            Text(formattedPreviewDate(date))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.88))
                        }
                    }
                }
                .foregroundStyle(.white)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [accent, accent.opacity(0.68)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                )

                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        AnniversaryFormatters.recurrence(
                            RecurrenceRule(
                                unit: viewModel.draft.recurrenceUnit,
                                interval: viewModel.draft.recurrenceInterval
                            ),
                            locale: locale
                        ),
                        systemImage: "repeat"
                    )
                    if !viewModel.draft.reminders.isEmpty {
                        Label(
                            AppLocalization.string("Reminders", locale: locale)
                                + " · \(viewModel.draft.reminders.count)",
                            systemImage: "bell"
                        )
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            }
            .padding(20)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("editor-live-preview")
    }

    private var draftPreviewOccurrence: Occurrence? {
        let record = AnniversaryRecord(
            title: viewModel.draft.title,
            calendarKind: viewModel.draft.calendarKind,
            date: viewModel.draft.date,
            isAllDay: viewModel.draft.isAllDay,
            recurrence: RecurrenceRule(
                unit: viewModel.draft.recurrenceUnit,
                interval: viewModel.draft.recurrenceInterval
            ),
            displayMode: viewModel.draft.displayMode
        )
        return try? OccurrenceCalculator().calculate(
            for: record,
            relativeTo: .now,
            timeZone: .current
        )
    }

    private func formattedPreviewDate(_ value: Date) -> String {
        if viewModel.draft.calendarKind == .chinese {
            return AnniversaryFormatters.dateWithLunar(
                value,
                isAllDay: viewModel.draft.isAllDay,
                locale: locale
            )
        }
        return AnniversaryFormatters.date(
            value,
            isAllDay: viewModel.draft.isAllDay,
            locale: locale
        )
    }
}
