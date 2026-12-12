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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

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
                primaryVerticalRatio: 0.54
            ) {
                ScrollView {
                    monthSurface(snapshot, expandedCells: true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                }
                .background(Color(uiColor: .systemGroupedBackground))
            } secondary: {
                editorialSecondaryStage(snapshot)
            }
        } else {
            ScrollView {
                VStack(spacing: 16) {
                    monthSurface(snapshot, expandedCells: false)
                    Divider().padding(.horizontal)
                    monthEventsList(snapshot, presentedAsPanel: false)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
        }
    }

    private func editorialSecondaryStage(_ snapshot: CalendarMonthSnapshot) -> some View {
        let filteredEvents = displayedEvents(from: snapshot)
        let spotlight = filteredEvents.first ?? snapshot.events.first

        return GeometryReader { proxy in
            let sideBySideBottom = proxy.size.width >= 540
            ScrollView {
                Group {
                    if sideBySideBottom, let spotlight {
                        HStack(alignment: .top, spacing: 14) {
                            calendarSpotlightCard(spotlight)
                                .frame(maxWidth: .infinity, alignment: .top)
                            VStack(spacing: 12) {
                                monthEventsList(snapshot, presentedAsPanel: true)
                                nextUpcomingMonthCard
                            }
                            .frame(maxWidth: .infinity, alignment: .top)
                        }
                    } else {
                        VStack(spacing: 14) {
                            if let spotlight {
                                calendarSpotlightCard(spotlight)
                            }
                            monthEventsList(snapshot, presentedAsPanel: true)
                            nextUpcomingMonthCard
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(Color(uiColor: .systemGroupedBackground))
        }
    }

    private func calendarSpotlightCard(_ item: AnniversaryPresentation) -> some View {
        let accent = CategoryStyle.color(for: item.record.category?.colorToken ?? "blue")
        return Button {
            inspectingPresentation = item
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Label(
                            item.record.category?.name
                                ?? AppLocalization.string("Nearest Important Day", locale: locale),
                            systemImage: item.record.category?.symbolName ?? "calendar"
                        )
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.2), in: Capsule())

                        if let next = item.occurrence.next {
                            Text(next, format: .dateTime.month().day())
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    Text(item.record.title)
                        .font(.title3.bold())
                        .lineLimit(2)
                    if let subtitle = eventSubtitle(for: item) {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.86))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(
                LinearGradient(
                    colors: [accent, accent.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("calendar-spotlight-card")
    }

    @ViewBuilder
    private var nextUpcomingMonthCard: some View {
        if let preview = viewModel.nextMonthPreview, let targetDate = preview.occurrence.next {
            let accent = CategoryStyle.color(for: preview.record.category?.colorToken ?? "blue")
            Button {
                selectedDate = nil
                viewModel.jumpToMonth(containing: targetDate, calendar: localizedCalendar)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: preview.record.category?.symbolName ?? "calendar")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                        .frame(width: 30, height: 30)
                        .background(accent.opacity(0.14), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Next Upcoming")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(preview.record.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(targetDate, format: .dateTime.year().month(.abbreviated).day())
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(Color.accentColor)
                    Image(systemName: "arrow.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar-next-upcoming-jump")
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

    private func monthSurface(_ snapshot: CalendarMonthSnapshot, expandedCells: Bool) -> some View {
        VStack(spacing: 12) {
            monthHeader
            weekdayHeader
            monthGrid(snapshot, expandedCells: expandedCells)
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
        LazyVGrid(columns: columns, spacing: 5) {
            ForEach(LocalizedCalendarLayout.weekdaySymbols(for: localizedCalendar), id: \.self) { symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func monthGrid(_ snapshot: CalendarMonthSnapshot, expandedCells: Bool) -> some View {
        LazyVGrid(columns: columns, spacing: expandedCells ? 6 : 6) {
            ForEach(Array(snapshot.cells.enumerated()), id: \.offset) { _, cell in
                if let date = cell {
                    let dayEvents = events(on: date, in: snapshot)
                    let isSelected =
                        selectedDate.map { localizedCalendar.isDate($0, inSameDayAs: date) } ?? false
                    if expandedCells {
                        expandedDayCell(date, events: dayEvents, isSelected: isSelected)
                    } else {
                        compactDayCell(date, events: dayEvents, isSelected: isSelected)
                    }
                } else {
                    Color.clear.frame(height: expandedCells ? 60 : 48)
                }
            }
        }
    }

    @ViewBuilder
    private func monthEventsList(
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
                    let accent = CategoryStyle.color(for: item.record.category?.colorToken ?? "blue")
                    Button {
                        inspectingPresentation = item
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(accent)
                                .frame(width: 9, height: 9)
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
                .padding(18)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
        } else {
            content
        }
    }

    private func expandedDayCell(
        _ date: Date,
        events: [AnniversaryPresentation],
        isSelected: Bool
    ) -> some View {
        let isToday = localizedCalendar.isDateInToday(date)
        let lunarLabel = AnniversaryInsights.shortChineseLunarDay(for: date, locale: locale)
        return Button {
            toggleSelectedDate(date)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 2) {
                    Text(date, format: .dateTime.day())
                        .font(
                            .subheadline.monospacedDigit().weight(isToday || isSelected ? .bold : .semibold)
                        )
                        .foregroundStyle(isSelected ? .white : (isToday ? Color.accentColor : .primary))
                    Spacer(minLength: 0)
                    if events.count > 1 {
                        Text(verbatim: "+\(events.count - 1)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
                    }
                }

                Spacer(minLength: 0)

                if let first = events.first {
                    let color = CategoryStyle.color(for: first.record.category?.colorToken ?? "blue")
                    Text(first.record.title)
                        .font(.system(size: 9.5, weight: .semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(isSelected ? .white : color)
                        .background(
                            isSelected ? .white.opacity(0.22) : color.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                        )
                } else if let lunarLabel {
                    Text(lunarLabel)
                        .font(.system(size: 9.5))
                        .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
                        .lineLimit(1)
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
            .background(
                expandedCellBackground(isSelected: isSelected, isToday: isToday),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                if isToday && !isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayAccessibilityLabel(date, hasEvent: !events.isEmpty))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func compactDayCell(
        _ date: Date,
        events: [AnniversaryPresentation],
        isSelected: Bool
    ) -> some View {
        let isToday = localizedCalendar.isDateInToday(date)
        let dotColors = events.map { CategoryStyle.color(for: $0.record.category?.colorToken ?? "blue") }
        return Button {
            toggleSelectedDate(date)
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
                compactCellBackground(isSelected: isSelected, isToday: isToday),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayAccessibilityLabel(date, hasEvent: !events.isEmpty))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func toggleSelectedDate(_ date: Date) {
        if let current = selectedDate, localizedCalendar.isDate(current, inSameDayAs: date) {
            selectedDate = nil
        } else {
            selectedDate = date
        }
    }

    private func expandedCellBackground(isSelected: Bool, isToday: Bool) -> Color {
        if isSelected { return Color.accentColor }
        if isToday { return Color.accentColor.opacity(0.1) }
        return Color(uiColor: .secondarySystemGroupedBackground)
    }

    private func compactCellBackground(isSelected: Bool, isToday: Bool) -> Color {
        if isSelected { return Color.accentColor }
        if isToday { return Color.accentColor.opacity(0.14) }
        return .clear
    }

    private func events(on date: Date, in snapshot: CalendarMonthSnapshot) -> [AnniversaryPresentation] {
        guard snapshot.hasEvent(on: date, calendar: localizedCalendar) else { return [] }
        return snapshot.events.filter { item in
            guard let next = item.occurrence.next else { return false }
            return localizedCalendar.isDate(next, inSameDayAs: date)
        }
    }

    private func displayedEvents(from snapshot: CalendarMonthSnapshot) -> [AnniversaryPresentation] {
        guard let selectedDate else { return snapshot.events }
        return snapshot.events.filter { item in
            guard let next = item.occurrence.next else { return false }
            return localizedCalendar.isDate(next, inSameDayAs: selectedDate)
        }
    }

    private func dayAccessibilityLabel(_ date: Date, hasEvent: Bool) -> String {
        date.formatted(date: .complete, time: .omitted)
            + (hasEvent ? ", " + AppLocalization.string("has an important day", locale: locale) : "")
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
