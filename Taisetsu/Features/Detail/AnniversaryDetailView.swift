import SwiftUI
import TaisetsuCore

struct AnniversaryDetailView: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let presentation: AnniversaryPresentation
    let foldPosture: TaisetsuFoldPosture
    let standCandidates: [AnniversaryPresentation]
    let onSelectStandCandidate: ((UUID) -> Void)?
    let onEdit: () -> Void
    let onSync: () async -> Void
    @State private var syncMessage: String?
    @State private var isSyncing = false

    init(
        presentation: AnniversaryPresentation,
        foldPosture: TaisetsuFoldPosture = .standard,
        standCandidates: [AnniversaryPresentation] = [],
        onSelectStandCandidate: ((UUID) -> Void)? = nil,
        onEdit: @escaping () -> Void,
        onSync: @escaping () async -> Void
    ) {
        self.presentation = presentation
        self.foldPosture = foldPosture
        self.standCandidates = standCandidates
        self.onSelectStandCandidate = onSelectStandCandidate
        self.onEdit = onEdit
        self.onSync = onSync
    }

    var body: some View {
        Group {
            if foldPosture.isTabletop {
                deskFlipStandLayout
            } else {
                standardDetailLayout
            }
        }
        .navigationTitle("Important Day Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit", systemImage: "pencil", action: onEdit)
            }
        }
    }

    // MARK: - Standard & Unfolded Keepsake Layout

    private var standardDetailLayout: some View {
        List {
            Section {
                keepsakeHeaderCard
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
            }
            Section("Date Rule") {
                LabeledContent("Calendar", value: calendarName)
                LabeledContent(
                    "Original Date",
                    value: displayDate(presentation.occurrence.original)
                )
                LabeledContent(
                    "Repeat",
                    value: AnniversaryFormatters.recurrence(
                        presentation.record.recurrence,
                        locale: locale
                    )
                )
                LabeledContent("Display", value: displayModeName)
            }
            if !upcomingMilestones.isEmpty {
                Section("Upcoming Dates") {
                    ForEach(upcomingMilestones, id: \.sequence) { milestone in
                        HStack {
                            Text(displayDate(milestone.date))
                            Spacer()
                            Text(milestone.date, format: .dateTime.weekday(.abbreviated).locale(locale))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if !presentation.record.reminders.isEmpty {
                Section("Reminders") {
                    ForEach(presentation.record.reminders) { reminder in
                        Label(reminderText(reminder), systemImage: "bell")
                    }
                }
            }
            Section("Organization") {
                LabeledContent(
                    "Category",
                    value: presentation.record.category?.name
                        ?? AppLocalization.string("No Category", locale: locale)
                )
                if !presentation.record.tags.isEmpty {
                    LabeledContent(
                        "Tags",
                        value: AppLocalization.list(
                            presentation.record.tags.map(\.name),
                            locale: locale
                        )
                    )
                }
                LabeledContent(
                    "Pinned",
                    value: AppLocalization.string(
                        presentation.record.isPinned ? "Yes" : "No",
                        locale: locale
                    )
                )
                LabeledContent(
                    "Widgets",
                    value: AppLocalization.string(
                        presentation.record.isVisibleInWidget ? "Shown" : "Hidden",
                        locale: locale
                    )
                )
            }
            if !presentation.record.notes.isEmpty {
                Section("Notes") { Text(presentation.record.notes) }
            }
            Section("Automatic Calendar Sync") {
                Label(
                    "This important day is managed automatically in the Taisetsu calendar.",
                    systemImage: "calendar.badge.clock"
                )
                .foregroundStyle(.secondary)
                Button("Sync Now", systemImage: "arrow.triangle.2.circlepath") {
                    triggerSync()
                }
                .disabled(isSyncing)
                if let syncMessage {
                    Text(syncMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .taisetsuReadableForm()
    }

    private var keepsakeHeaderCard: some View {
        let accent = categoryColor
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Label(
                    presentation.record.category?.name
                        ?? AppLocalization.string("No Category", locale: locale),
                    systemImage: presentation.record.category?.symbolName ?? "calendar"
                )
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.white.opacity(0.18), in: Capsule())

                Spacer()

                if presentation.record.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.subheadline)
                        .accessibilityLabel("Pinned")
                }
            }

            Text(presentation.record.title)
                .font(.title2.bold())
                .lineLimit(3)

            Text(primaryRelativeText)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.65)
                .contentTransition(.numericText())

            if let secondaryMetric = companionCountUpText {
                Text(secondaryMetric)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.16), in: Capsule())
            }

            if let next = presentation.occurrence.next {
                Text(displayDate(next))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.88))
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [accent, accent.opacity(0.7)],
                startPoint: gradientStartPoint,
                endPoint: gradientEndPoint
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
        }
    }

    // MARK: - Tabletop Desk Flip Stand Layout (iPhone Duo Partially Open with Horizontal Crease)

    private var deskFlipStandLayout: some View {
        TaisetsuSplitArrangement(axes: [.vertical], primaryVerticalRatio: 0.52) {
            standingCalendarFace
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 10)
        } secondary: {
            deskControlDeck
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: presentation.id)
    }

    private var standingCalendarFace: some View {
        let accent = categoryColor
        return VStack(spacing: 12) {
            HStack {
                Label(
                    presentation.record.category?.name
                        ?? AppLocalization.string("Nearest Important Day", locale: locale),
                    systemImage: presentation.record.category?.symbolName ?? "calendar"
                )
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.white.opacity(0.18), in: Capsule())

                Spacer()

                if presentation.record.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.subheadline)
                        .accessibilityLabel("Pinned")
                }
            }

            Spacer(minLength: 4)

            Text(presentation.record.title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Text(primaryRelativeText)
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.45)
                .lineLimit(1)
                .contentTransition(.numericText())

            if let secondaryMetric = companionCountUpText {
                Text(secondaryMetric)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
            }

            if let next = presentation.occurrence.next {
                Text(displayDate(next))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white.opacity(0.86))
                    .multilineTextAlignment(.center)
            }

            Spacer(minLength: 4)
        }
        .foregroundStyle(.white)
        .padding(24)
        .taisetsuClearOfHardwareOcclusions()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [accent, accent.opacity(0.68)],
                startPoint: gradientStartPoint,
                endPoint: gradientEndPoint
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
        }
        .accessibilityIdentifier("desk-flip-stand-face")
    }

    private var deskControlDeck: some View {
        VStack(alignment: .leading, spacing: 14) {
            if standCandidates.count > 1, let onSelectStandCandidate {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(standCandidates) { candidate in
                            let isCurrent = candidate.id == presentation.id
                            let dotColor = CategoryStyle.color(
                                for: candidate.record.category?.colorToken ?? "blue"
                            )
                            Button {
                                onSelectStandCandidate(candidate.id)
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(isCurrent ? .white : dotColor)
                                        .frame(width: 7, height: 7)
                                    Text(candidate.record.title)
                                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .foregroundStyle(isCurrent ? .white : .primary)
                                .background(
                                    isCurrent ? dotColor : Color(uiColor: .secondarySystemGroupedBackground),
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if !presentation.record.notes.isEmpty {
                        Text(presentation.record.notes)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    HStack(spacing: 12) {
                        Label(
                            AnniversaryFormatters.recurrence(
                                presentation.record.recurrence,
                                locale: locale
                            ),
                            systemImage: "repeat"
                        )
                        if let firstReminder = presentation.record.reminders.first {
                            Label(reminderText(firstReminder), systemImage: "bell")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    if let syncMessage {
                        Text(syncMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }

            HStack(spacing: 12) {
                Button(action: onEdit) {
                    Label("Edit", systemImage: "pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    triggerSync()
                } label: {
                    Label("Sync Now", systemImage: "arrow.triangle.2.circlepath")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(isSyncing)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("desk-flip-stand-deck")
    }

    // MARK: - Helpers

    private var categoryColor: Color {
        CategoryStyle.color(for: presentation.record.category?.colorToken ?? "blue")
    }

    private var primaryRelativeText: String {
        AnniversaryFormatters.relative(
            presentation.occurrence,
            mode: presentation.record.displayMode,
            locale: locale
        )
    }

    private var companionCountUpText: String? {
        guard presentation.record.displayMode == .both,
            presentation.occurrence.next != nil
        else { return nil }
        return AnniversaryFormatters.relative(
            presentation.occurrence,
            mode: .countUp,
            locale: locale
        )
    }

    private var upcomingMilestones: [ScheduledOccurrence] {
        guard presentation.record.recurrence.unit != nil,
            let next = presentation.occurrence.next,
            let start = Calendar.current.date(byAdding: .day, value: 1, to: next),
            let end = Calendar.current.date(byAdding: .year, value: 10, to: start)
        else { return [] }
        return (try? OccurrenceCalculator().occurrences(
            for: presentation.record,
            from: start,
            through: end,
            maxCount: 3,
            timeZone: .current
        )) ?? []
    }

    /// Subtle paper-sheen shift driven by the physical hinge angle while respecting Reduce Motion.
    private var gradientStartPoint: UnitPoint {
        guard !reduceMotion, let angle = foldPosture.angleDegrees else { return .topLeading }
        let normalized = min(max((angle - 60) / 120, 0), 1)
        return UnitPoint(x: 0.15 * normalized, y: 0.05 + 0.15 * (1 - normalized))
    }

    private var gradientEndPoint: UnitPoint {
        guard !reduceMotion, let angle = foldPosture.angleDegrees else { return .bottomTrailing }
        let normalized = min(max((angle - 60) / 120, 0), 1)
        return UnitPoint(x: 0.85 + 0.15 * normalized, y: 0.95 - 0.1 * (1 - normalized))
    }

    private var displayModeName: String {
        switch presentation.record.displayMode {
        case .countdown: AppLocalization.string("Countdown", locale: locale)
        case .countUp: AppLocalization.string("Count Up", locale: locale)
        case .both: AppLocalization.string("Show Both", locale: locale)
        }
    }

    private var calendarName: String {
        AppLocalization.string(
            presentation.record.calendarKind == .gregorian ? "Gregorian" : "Chinese Lunar",
            locale: locale
        )
    }

    private func reminderText(_ reminder: ReminderSpec) -> String {
        guard let minutes = reminder.timeOfDayMinutes else {
            return AnniversaryFormatters.reminderOffset(reminder.offsetMinutes, locale: locale)
        }
        let date = Calendar.current.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: .now
        ) ?? .now
        let formattedTime = date.formatted(.dateTime.hour().minute().locale(locale))
        return "\(AppLocalization.string("On Event Day", locale: locale)) · \(formattedTime)"
    }

    private func displayDate(_ value: Date) -> String {
        if presentation.record.calendarKind == .chinese {
            return AnniversaryFormatters.dateWithLunar(
                value,
                isAllDay: presentation.record.isAllDay,
                locale: locale
            )
        }
        return AnniversaryFormatters.date(
            value,
            isAllDay: presentation.record.isAllDay,
            locale: locale
        )
    }

    private func triggerSync() {
        isSyncing = true
        Task {
            await onSync()
            syncMessage = AppLocalization.string("Sync requested", locale: locale)
            isSyncing = false
        }
    }
}
