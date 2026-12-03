import SwiftUI
import TaisetsuCore

struct CalendarView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale
    let repository: AnniversaryRepository
    let reconciliationCoordinator: ReconciliationCoordinator
    @State private var viewModel: CalendarViewModel
    @State private var selectedDate: Date?
    @State private var inspectingPresentation: AnniversaryPresentation?
    @State private var editingRecord: AnniversaryRecord?

    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    init(
        repository: AnniversaryRepository,
        reconciliationCoordinator: ReconciliationCoordinator
    ) {
        self.repository = repository
        self.reconciliationCoordinator = reconciliationCoordinator
        _viewModel = State(initialValue: CalendarViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let snapshot = viewModel.currentSnapshot(calendar: localizedCalendar) {
                    calendarContent(snapshot)
                } else {
                    loadingSurface
                }
            }
            .navigationTitle("Calendar")
            .toolbar {
                if !isDisplayingCurrentMonth {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Today", systemImage: "calendar.circle") {
                            selectedDate = nil
                            viewModel.jumpToToday(calendar: localizedCalendar)
                        }
                        .accessibilityIdentifier("calendar-today")
                    }
                }
            }
            .task(id: viewModel.displayedMonth) {
                selectedDate = nil
                await viewModel.refresh(calendar: localizedCalendar, timeZone: .current)
            }
            .sheet(item: $inspectingPresentation) { presentation in
                NavigationStack {
                    AnniversaryDetailView(
                        presentation: presentation,
                        onEdit: {
                            inspectingPresentation = nil
                            editingRecord = presentation.record
                        },
                        onSync: { await reconciliationCoordinator.reconcile() }
                    )
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done", systemImage: "checkmark") {
                                inspectingPresentation = nil
                            }
                        }
                    }
                }
                .presentationSizing(
                    TaisetsuAdaptiveSheetSizing(horizontalSizeClass: horizontalSizeClass)
                )
            }
            .sheet(item: $editingRecord) { record in
                AnniversaryEditorView(
                    repository: repository,
                    record: record,
                    onDeleted: {
                        Task {
                            await viewModel.refresh(calendar: localizedCalendar, timeZone: .current)
                            await reconciliationCoordinator.reconcile()
                        }
                    }
                ) { _, _ in
                    Task {
                        await viewModel.refresh(calendar: localizedCalendar, timeZone: .current)
                        await reconciliationCoordinator.reconcile()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func calendarContent(_ snapshot: CalendarMonthSnapshot) -> some View {
        if horizontalSizeClass == .regular {
            // Regular width (iPhone Duo unfolded in landscape, portrait, or tabletop; iPad):
            // ArrangementView splits cleanly along the physical fold so the 7-column grid
            // never straddles a vertical or horizontal crease.
            TaisetsuSplitArrangement(
                axes: [.horizontal, .vertical],
                primaryHorizontalRatio: 0.5,
                primaryVerticalRatio: 0.56
            ) {
                ScrollView {
                    monthSurface(snapshot)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                }
            } secondary: {
                ScrollView {
                    monthEvents(snapshot, presentedAsPanel: true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                }
            }
        } else {
            ScrollView {
                VStack(spacing: 16) {
                    monthSurface(snapshot)
                    Divider().padding(.horizontal)
                    monthEvents(snapshot, presentedAsPanel: false)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
    }

    private var loadingSurface: some View {
        ScrollView {
            VStack(spacing: 16) {
                monthHeader
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 280)
            }
            .frame(maxWidth: TaisetsuAdaptiveLayout.formMaxWidth)
            .frame(maxWidth: .infinity)
            .padding(.vertical)
        }
    }

    private func monthSurface(_ snapshot: CalendarMonthSnapshot) -> some View {
        VStack(spacing: 14) {
            monthHeader
            weekdayHeader
            monthGrid(snapshot)
        }
    }

    private var monthHeader: some View {
        HStack {
            Button("Previous Month", systemImage: "chevron.left") {
                viewModel.moveMonth(-1, calendar: localizedCalendar)
            }
            .labelStyle(.iconOnly)
            .accessibilityIdentifier("calendar-previous-month")
            Spacer()
            Text(viewModel.displayedMonth, format: .dateTime.year().month(.wide))
                .font(.title3.bold())
                .accessibilityIdentifier("calendar-month-title")
            Spacer()
            Button("Next Month", systemImage: "chevron.right") {
                viewModel.moveMonth(1, calendar: localizedCalendar)
            }
            .labelStyle(.iconOnly)
            .accessibilityIdentifier("calendar-next-month")
        }
        .padding(.horizontal, 4)
    }

    private var weekdayHeader: some View {
        LazyVGrid(columns: columns) {
            ForEach(LocalizedCalendarLayout.weekdaySymbols(for: localizedCalendar), id: \.self) { symbol in
                Text(symbol)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func monthGrid(_ snapshot: CalendarMonthSnapshot) -> some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(snapshot.cells.enumerated()), id: \.offset) { _, cell in
                if let date = cell {
                    let dots = eventColors(on: date, in: snapshot)
                    dayCell(
                        date,
                        dotColors: dots,
                        isSelected: selectedDate.map { localizedCalendar.isDate($0, inSameDayAs: date) } ?? false
                    )
                } else {
                    Color.clear.frame(height: 48)
                }
            }
        }
    }

    @ViewBuilder
    private func monthEvents(
        _ snapshot: CalendarMonthSnapshot,
        presentedAsPanel: Bool
    ) -> some View {
        let filteredEvents = displayedEvents(from: snapshot)
        let content = VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                if let selectedDate {
                    Text(selectedDate, format: .dateTime.month().day())
                        .font(.headline)
                    Spacer()
                    Button("All", systemImage: "xmark.circle.fill") {
                        self.selectedDate = nil
                    }
                    .font(.subheadline)
                    .labelStyle(.titleAndIcon)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                } else {
                    Text("Important Days This Month")
                        .font(.headline)
                }
            }

            if filteredEvents.isEmpty {
                Text("No important days this month")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(filteredEvents) { item in
                    Button {
                        inspectingPresentation = item
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.record.category?.symbolName ?? "calendar")
                                .foregroundStyle(
                                    CategoryStyle.color(for: item.record.category?.colorToken ?? "blue")
                                )
                                .frame(width: 28, height: 28)
                                .background(.quaternary, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.record.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                if let subtitle = eventSubtitle(for: item) {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if let next = item.occurrence.next {
                                Text(next, format: .dateTime.month().day())
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if item.id != filteredEvents.last?.id {
                        Divider()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        if presentedAsPanel {
            content
                .padding(20)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            content
        }
    }

    private func dayCell(_ date: Date, dotColors: [Color], isSelected: Bool) -> some View {
        let isToday = localizedCalendar.isDateInToday(date)
        return Button {
            if let current = selectedDate, localizedCalendar.isDate(current, inSameDayAs: date) {
                selectedDate = nil
            } else {
                selectedDate = date
            }
        } label: {
            VStack(spacing: 4) {
                Text(date, format: .dateTime.day())
                    .font(.body.monospacedDigit().weight(isToday || isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .white : (isToday ? Color.accentColor : .primary))
                HStack(spacing: 3) {
                    if dotColors.isEmpty {
                        Circle()
                            .fill(.clear)
                            .frame(width: 5, height: 5)
                    } else {
                        ForEach(Array(dotColors.prefix(3).enumerated()), id: \.offset) { _, color in
                            Circle()
                                .fill(isSelected ? .white : color)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                dayCellBackground(isSelected: isSelected, isToday: isToday),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            date.formatted(date: .complete, time: .omitted)
                + (!dotColors.isEmpty
                    ? ", " + AppLocalization.string("has an important day", locale: locale) : "")
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func dayCellBackground(isSelected: Bool, isToday: Bool) -> Color {
        if isSelected { return Color.accentColor }
        if isToday { return Color.accentColor.opacity(0.14) }
        return .clear
    }

    private func eventColors(on date: Date, in snapshot: CalendarMonthSnapshot) -> [Color] {
        guard snapshot.hasEvent(on: date, calendar: localizedCalendar) else { return [] }
        return snapshot.events.compactMap { item -> Color? in
            guard let next = item.occurrence.next,
                localizedCalendar.isDate(next, inSameDayAs: date)
            else { return nil }
            return CategoryStyle.color(for: item.record.category?.colorToken ?? "blue")
        }
    }

    private func displayedEvents(from snapshot: CalendarMonthSnapshot) -> [AnniversaryPresentation] {
        guard let selectedDate else { return snapshot.events }
        return snapshot.events.filter { item in
            guard let next = item.occurrence.next else { return false }
            return localizedCalendar.isDate(next, inSameDayAs: selectedDate)
        }
    }

    private var isDisplayingCurrentMonth: Bool {
        localizedCalendar.isDate(viewModel.displayedMonth, equalTo: .now, toGranularity: .month)
    }

    private func eventSubtitle(for item: AnniversaryPresentation) -> String? {
        guard let date = item.occurrence.next else { return item.record.category?.name }
        let dateContext =
            item.record.calendarKind == .chinese
            ? AnniversaryFormatters.lunarMonthDay(date, locale: locale)
            : date.formatted(.dateTime.weekday(.wide).locale(locale))
        if let categoryName = item.record.category?.name {
            return "\(categoryName) · \(dateContext)"
        }
        return dateContext
    }

    private var localizedCalendar: Calendar {
        var value = calendar
        value.locale = locale
        return value
    }
}
