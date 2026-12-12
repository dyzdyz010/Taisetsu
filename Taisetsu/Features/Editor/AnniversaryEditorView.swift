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
                let isRegular = horizontalSizeClass == .regular
                let showsSideStudio =
                    isRegular && proxy.size.width >= TaisetsuAdaptiveLayout.sideBySideMinimumWidth
                let showsTopStrip = isRegular && !showsSideStudio && proxy.size.height >= 640

                // Keep editorForm at a constant structural slot (VStack.1 -> HStack.1) across
                // compact, portrait-regular, and landscape-regular transitions so opening, closing,
                // or rotating iPhone Duo never rebuilds the Form or drops keyboard focus.
                VStack(spacing: 0) {
                    if showsTopStrip {
                        portraitPreviewStrip
                        Divider()
                    }
                    HStack(spacing: 0) {
                        if showsSideStudio {
                            landscapeLiveStudio
                                .frame(width: min(330, proxy.size.width * 0.44))
                            Divider()
                        }
                        editorForm
                    }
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

    // MARK: - Landscape Side Studio (App Card + Live Small Widget + Schedule Forecast)

    private var landscapeLiveStudio: some View {
        let accent = previewAccentColor
        let occurrence = draftPreviewOccurrence

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Preview")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                liveAppPreviewCard(accent: accent, occurrence: occurrence, compact: false)

                liveSmallWidgetCard(accent: accent, occurrence: occurrence)

                liveScheduleForecastCard(accent: accent)
            }
            .padding(18)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("editor-live-preview")
    }

    // MARK: - Portrait Regular-Width Top Preview Strip

    private var portraitPreviewStrip: some View {
        let accent = previewAccentColor
        let occurrence = draftPreviewOccurrence

        return HStack(spacing: 12) {
            liveAppPreviewCard(accent: accent, occurrence: occurrence, compact: true)
            liveSmallWidgetBadge(accent: accent, occurrence: occurrence)
                .frame(width: 144)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("editor-live-preview")
    }

    private func liveAppPreviewCard(
        accent: Color,
        occurrence: Occurrence?,
        compact: Bool
    ) -> some View {
        let progress = occurrence.flatMap { AnniversaryInsights.cycleProgress(for: $0) }
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                HStack(spacing: 6) {
                    Label(
                        selectedCategory?.displayName()
                            ?? AppLocalization.string("No Category", locale: locale),
                        systemImage: selectedCategory?.symbolName ?? "calendar"
                    )
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(.white.opacity(0.18), in: Capsule())

                    if viewModel.draft.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .accessibilityLabel("Pinned")
                    }
                }

                Text(previewDisplayTitle)
                    .font(compact ? .headline : .title3.bold())
                    .lineLimit(compact ? 1 : 2)

                if let occurrence {
                    Text(
                        AnniversaryFormatters.relative(
                            occurrence,
                            mode: viewModel.draft.displayMode,
                            locale: locale
                        )
                    )
                    .font(.system(compact ? .title3 : .title, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())

                    if let date = occurrence.next ?? occurrence.previous {
                        Text(formattedPreviewDate(date))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.88))
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let progress, !compact {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.22), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(.white, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption2.monospacedDigit().bold())
                }
                .frame(width: 54, height: 54)
            }
        }
        .foregroundStyle(.white)
        .padding(compact ? 14 : 18)
        .background(
            LinearGradient(
                colors: [accent, accent.opacity(0.68)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: compact ? 18 : 22, style: .continuous)
        )
    }

    private func liveSmallWidgetCard(accent: Color, occurrence: Occurrence?) -> some View {
        let isVisible = viewModel.draft.isVisibleInWidget
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Widgets", systemImage: "square.grid.2x2")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(
                    AppLocalization.string(isVisible ? "Shown" : "Hidden", locale: locale)
                )
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isVisible ? Color.green : Color.secondary)
            }

            HStack(spacing: 8) {
                if viewModel.draft.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(previewDisplayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer()
                if let indicator = widgetDayCountText(from: occurrence) {
                    Label(
                        indicator,
                        systemImage: viewModel.draft.displayMode == .countUp
                            ? "arrow.up.forward" : "hourglass.bottomhalf.filled"
                    )
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(
                        viewModel.draft.displayMode == .countUp ? Color.orange : Color.accentColor)
                }
            }
            .padding(12)
            .background(
                Color(uiColor: .tertiarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .opacity(isVisible ? 1 : 0.42)
        }
        .padding(14)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    private func liveSmallWidgetBadge(accent: Color, occurrence: Occurrence?) -> some View {
        let isVisible = viewModel.draft.isVisibleInWidget
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "square.grid.2x2")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Circle()
                    .fill(isVisible ? Color.green : Color.secondary.opacity(0.4))
                    .frame(width: 7, height: 7)
            }
            Text(previewDisplayTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .lineLimit(1)
            if let indicator = widgetDayCountText(from: occurrence) {
                Text(indicator)
                    .font(.headline.monospacedDigit().bold())
                    .foregroundStyle(.primary)
            }
            Text(AppLocalization.string(isVisible ? "Shown" : "Hidden", locale: locale))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxHeight: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .opacity(isVisible ? 1 : 0.55)
    }

    private func liveScheduleForecastCard(accent: Color) -> some View {
        let upcoming = draftUpcomingDates
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Upcoming Dates", systemImage: "repeat")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(
                    AnniversaryFormatters.recurrence(
                        RecurrenceRule(
                            unit: viewModel.draft.recurrenceUnit,
                            interval: viewModel.draft.recurrenceInterval
                        ),
                        locale: locale
                    )
                )
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }

            if upcoming.isEmpty {
                if let single = draftPreviewOccurrence?.original {
                    Text(formattedPreviewDate(single))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(Array(upcoming.enumerated()), id: \.offset) { index, date in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(accent.opacity(index == 0 ? 1 : 0.45))
                            .frame(width: 7, height: 7)
                        Text(formattedPreviewDate(date))
                            .font(.footnote.weight(index == 0 ? .semibold : .regular))
                            .lineLimit(1)
                    }
                }
            }

            if !viewModel.draft.reminders.isEmpty {
                Label(
                    AppLocalization.string("Reminders", locale: locale)
                        + " · \(viewModel.draft.reminders.count)",
                    systemImage: "bell"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }

    // MARK: - Draft Preview Calculations

    private var selectedCategory: CategoryModel? {
        viewModel.categories.first { $0.id == viewModel.draft.categoryID }
    }

    private var previewAccentColor: Color {
        CategoryStyle.color(for: selectedCategory?.colorToken ?? "blue")
    }

    private var previewDisplayTitle: String {
        viewModel.draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AppLocalization.string("New Important Day", locale: locale)
            : viewModel.draft.title
    }

    private var draftRecord: AnniversaryRecord {
        AnniversaryRecord(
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
    }

    private var draftPreviewOccurrence: Occurrence? {
        try? OccurrenceCalculator().calculate(
            for: draftRecord,
            relativeTo: .now,
            timeZone: .current
        )
    }

    private var draftUpcomingDates: [Date] {
        guard viewModel.draft.recurrenceUnit != nil,
            let end = Calendar.current.date(byAdding: .year, value: 10, to: .now)
        else { return [] }
        return
            (try? OccurrenceCalculator().occurrences(
                for: draftRecord,
                from: .now,
                through: end,
                maxCount: 2,
                timeZone: .current
            ).map(\.date)) ?? []
    }

    private func widgetDayCountText(from occurrence: Occurrence?) -> String? {
        guard let occurrence else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let target: Date
        if viewModel.draft.displayMode == .countUp {
            target = calendar.startOfDay(for: occurrence.original)
            let days = max(0, calendar.dateComponents([.day], from: target, to: today).day ?? 0)
            return "\(days)"
        }
        guard let next = occurrence.next else { return nil }
        let days = max(
            0, calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: next)).day ?? 0)
        return "\(days)"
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
