import SwiftUI
import TaisetsuCore

struct AnniversaryDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let presentation: AnniversaryPresentation
    let foldPosture: TaisetsuFoldPosture
    let standCandidates: [AnniversaryPresentation]
    @Binding var isFocusCanvas: Bool
    let showsFocusToggle: Bool
    let onSelectStandCandidate: ((UUID) -> Void)?
    let onEdit: () -> Void
    let onSync: () async -> Void
    @State private var syncMessage: String?
    @State private var isSyncing = false

    init(
        presentation: AnniversaryPresentation,
        foldPosture: TaisetsuFoldPosture = .standard,
        standCandidates: [AnniversaryPresentation] = [],
        isFocusCanvas: Binding<Bool>? = nil,
        onSelectStandCandidate: ((UUID) -> Void)? = nil,
        onEdit: @escaping () -> Void,
        onSync: @escaping () async -> Void
    ) {
        self.presentation = presentation
        self.foldPosture = foldPosture
        self.standCandidates = standCandidates
        self._isFocusCanvas = isFocusCanvas ?? .constant(false)
        self.showsFocusToggle = isFocusCanvas != nil
        self.onSelectStandCandidate = onSelectStandCandidate
        self.onEdit = onEdit
        self.onSync = onSync
    }

    var body: some View {
        Group {
            if foldPosture.isTabletop {
                deskFlipStandLayout
            } else if horizontalSizeClass == .regular && (foldPosture.isBook || isFocusCanvas) {
                bookFocusSpreadLayout
            } else if horizontalSizeClass == .regular {
                editorialBentoLayout
            } else {
                compactListLayout
            }
        }
        .navigationTitle("Important Day Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if horizontalSizeClass == .regular && showsFocusToggle && !foldPosture.isTabletop
                && !foldPosture.isBook
            {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(
                        isFocusCanvas ? "Exit Focus" : "Focus",
                        systemImage: isFocusCanvas
                            ? "arrow.down.right.and.arrow.up.left"
                            : "arrow.up.left.and.arrow.down.right"
                    ) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                            isFocusCanvas.toggle()
                        }
                    }
                    .accessibilityIdentifier("toggle-focus-canvas")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Edit", systemImage: "pencil", action: onEdit)
            }
        }
    }

    // MARK: - 1. Regular Width: Editorial Bento Canvas (Landscape 1-screen & Portrait adaptive)

    private var editorialBentoLayout: some View {
        GeometryReader { proxy in
            let usesTwoColumns = proxy.size.width >= 430
            ScrollView {
                VStack(spacing: 14) {
                    keepsakeHeroCard(compactHeight: proxy.size.width > proxy.size.height)

                    if usesTwoColumns {
                        HStack(alignment: .top, spacing: 14) {
                            timeScaleCard
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            upcomingOrRuleCard
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        timeScaleCard
                        upcomingOrRuleCard
                    }

                    if !presentation.record.notes.isEmpty && usesTwoColumns {
                        HStack(alignment: .top, spacing: 14) {
                            keepsakeNoteCard
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            rulesAndSyncCard
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        if !presentation.record.notes.isEmpty {
                            keepsakeNoteCard
                        }
                        rulesAndSyncCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        }
    }

    // MARK: - 2. Book Pose / Focus Canvas (Symmetric Poster Left + Milestones Right along Vertical Fold)

    private var bookFocusSpreadLayout: some View {
        TaisetsuSplitArrangement(axes: [.horizontal], primaryHorizontalRatio: 0.5) {
            fullKeepsakePoster
                .padding(18)
        } secondary: {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if standCandidates.count > 1, let onSelectStandCandidate {
                        quickSwitcherStrip(onSelect: onSelectStandCandidate)
                    }
                    timeScaleCard
                    if !upcomingMilestones.isEmpty {
                        upcomingTimelineCard
                    }
                    rulesAndSyncCard
                }
                .padding(18)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: presentation.id)
    }

    private var fullKeepsakePoster: some View {
        let accent = categoryColor
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                categoryGlassPill
                Spacer()
                if presentation.record.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.subheadline)
                        .accessibilityLabel("Pinned")
                }
            }

            Spacer(minLength: 8)

            Text(presentation.record.title)
                .font(.title.bold())
                .lineLimit(3)

            Text(primaryRelativeText)
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.45)
                .lineLimit(1)
                .contentTransition(.numericText())

            if let secondaryMetric = companionCountUpText {
                Text(secondaryMetric)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.2), in: Capsule())
            }

            if let next = presentation.occurrence.next {
                Text(displayDate(next))
                    .font(.headline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
            }

            Spacer(minLength: 8)

            if !presentation.record.notes.isEmpty {
                Text(verbatim: "“\(presentation.record.notes)”")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(3)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        .white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .foregroundStyle(.white)
        .padding(26)
        .taisetsuClearOfHardwareOcclusions()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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
                .strokeBorder(.white.opacity(0.2), lineWidth: 1)
        }
        .accessibilityIdentifier("book-keepsake-poster")
    }

    // MARK: - 3. Tabletop Desk Flip Stand (Horizontal Fold: Top Standing Face + Bottom Control Deck)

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
                categoryGlassPill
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
        VStack(alignment: .leading, spacing: 12) {
            if standCandidates.count > 1, let onSelectStandCandidate {
                quickSwitcherStrip(onSelect: onSelectStandCandidate)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let milestone = nextMilestone {
                        HStack {
                            Label(
                                AppLocalization.format("Day %lld", milestone.dayNumber, locale: locale),
                                systemImage: "flag.checkered"
                            )
                            .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(AnniversaryFormatters.relativeDays(milestone.remainingDays, locale: locale))
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(categoryColor)
                        }
                    }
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

    // MARK: - 4. Compact Width Layout (Outer Display & Standard iPhone)

    private var compactListLayout: some View {
        List {
            Section {
                keepsakeHeroCard(compactHeight: false)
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

    // MARK: - Editorial Bento Cards

    private func keepsakeHeroCard(compactHeight: Bool) -> some View {
        let accent = categoryColor
        let progress = AnniversaryInsights.cycleProgress(for: presentation.occurrence)

        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: compactHeight ? 8 : 12) {
                HStack(spacing: 8) {
                    categoryGlassPill
                    if presentation.record.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption)
                            .accessibilityLabel("Pinned")
                    }
                }

                Text(presentation.record.title)
                    .font(compactHeight ? .title3.bold() : .title2.bold())
                    .lineLimit(2)

                Text(primaryRelativeText)
                    .font(.system(compactHeight ? .title : .largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.65)
                    .contentTransition(.numericText())

                if let secondaryMetric = companionCountUpText {
                    Text(secondaryMetric)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                }

                if let next = presentation.occurrence.next {
                    Text(displayDate(next))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.88))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let progress {
                cycleProgressRing(progress: progress, diameter: compactHeight ? 74 : 84)
            }
        }
        .foregroundStyle(.white)
        .padding(compactHeight ? 18 : 22)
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

    private func cycleProgressRing(progress: Double, diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.22), lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(.white, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.callout.monospacedDigit().bold())
                Text("Cycle")
                    .font(.caption2)
                    .opacity(0.85)
            }
        }
        .frame(width: diameter, height: diameter)
    }

    private var timeScaleCard: some View {
        let breakdown = AnniversaryInsights.breakdown(
            for: presentation.occurrence,
            mode: presentation.record.displayMode
        )
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label("Time Breakdown", systemImage: "hourglass")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Text(displayModeName)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                unitTile(value: breakdown.years, label: "Years")
                unitTile(value: breakdown.months, label: "Months")
                unitTile(value: breakdown.days, label: "Days")
            }

            if let milestone = nextMilestone {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(AppLocalization.format("Day %lld", milestone.dayNumber, locale: locale))
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(AnniversaryFormatters.relativeDays(milestone.remainingDays, locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(categoryColor)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(categoryColor.opacity(0.16))
                            Capsule()
                                .fill(categoryColor)
                                .frame(width: max(6, geo.size.width * milestone.progress))
                        }
                    }
                    .frame(height: 5)
                    Text(AnniversaryFormatters.date(milestone.date, isAllDay: true, locale: locale))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func unitTile(value: Int, label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number)
                .font(.title3.monospacedDigit().bold())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            Color(uiColor: .tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    @ViewBuilder
    private var upcomingOrRuleCard: some View {
        if !upcomingMilestones.isEmpty {
            upcomingTimelineCard
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Label("Date Rule", systemImage: "calendar.badge.clock")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                LabeledContent("Calendar", value: calendarName)
                    .font(.subheadline)
                LabeledContent(
                    "Original Date",
                    value: displayDate(presentation.occurrence.original)
                )
                .font(.subheadline)
                LabeledContent(
                    "Repeat",
                    value: AnniversaryFormatters.recurrence(
                        presentation.record.recurrence,
                        locale: locale
                    )
                )
                .font(.subheadline)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
        }
    }

    private var upcomingTimelineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Label("Upcoming Dates", systemImage: "calendar")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Text(
                    AnniversaryFormatters.recurrence(
                        presentation.record.recurrence,
                        locale: locale
                    )
                )
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(upcomingMilestones.enumerated()), id: \.element.sequence) { index, milestone in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(categoryColor.opacity(index == 0 ? 1 : (index == 1 ? 0.55 : 0.3)))
                            .frame(width: 8, height: 8)
                        Text(displayDate(milestone.date))
                            .font(.subheadline.weight(index == 0 ? .semibold : .regular))
                            .lineLimit(1)
                        Spacer()
                        Text(milestone.date, format: .dateTime.weekday(.abbreviated).locale(locale))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private var keepsakeNoteCard: some View {
        let paperBackground =
            colorScheme == .dark
            ? Color(red: 0.16, green: 0.14, blue: 0.10)
            : Color(red: 1.0, green: 0.985, blue: 0.945)
        let paperBorder =
            colorScheme == .dark
            ? Color(red: 0.28, green: 0.23, blue: 0.14)
            : Color(red: 0.94, green: 0.87, blue: 0.72)

        return VStack(alignment: .leading, spacing: 8) {
            Label("Notes", systemImage: "quote.opening")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(presentation.record.notes)
                .font(.body)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            paperBackground,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(paperBorder, lineWidth: 1)
        }
    }

    private var rulesAndSyncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Organization", systemImage: "slider.horizontal.3")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Sync Now", systemImage: "arrow.triangle.2.circlepath") {
                    triggerSync()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isSyncing)
            }

            ViewThatFits(in: .vertical) {
                HStack(spacing: 8) {
                    metaChip(calendarName, icon: "globe")
                    metaChip(
                        AppLocalization.string(
                            presentation.record.isVisibleInWidget ? "Shown" : "Hidden",
                            locale: locale
                        ),
                        icon: "square.grid.2x2"
                    )
                    if let firstTag = presentation.record.tags.first {
                        metaChip("#\(firstTag.name)", icon: nil)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    metaChip(calendarName, icon: "globe")
                    metaChip(
                        AppLocalization.string(
                            presentation.record.isVisibleInWidget ? "Shown" : "Hidden",
                            locale: locale
                        ),
                        icon: "square.grid.2x2"
                    )
                }
            }

            if !presentation.record.reminders.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(presentation.record.reminders) { reminder in
                        Label(reminderText(reminder), systemImage: "bell")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            LabeledContent(
                "Original Date",
                value: displayDate(presentation.occurrence.original)
            )
            .font(.footnote)
            .foregroundStyle(.secondary)

            if let syncMessage {
                Text(syncMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }

    private func metaChip(_ text: String, icon: String?) -> some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2)
            }
            Text(text)
                .font(.caption.weight(.medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(uiColor: .tertiarySystemGroupedBackground), in: Capsule())
    }

    private var categoryGlassPill: some View {
        Label(
            presentation.record.category?.name
                ?? AppLocalization.string("No Category", locale: locale),
            systemImage: presentation.record.category?.symbolName ?? "calendar"
        )
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.white.opacity(0.18), in: Capsule())
    }

    private func quickSwitcherStrip(onSelect: @escaping (UUID) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(standCandidates) { candidate in
                    let isCurrent = candidate.id == presentation.id
                    let dotColor = CategoryStyle.color(
                        for: candidate.record.category?.colorToken ?? "blue"
                    )
                    Button {
                        onSelect(candidate.id)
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

    private var nextMilestone: AnniversaryMilestone? {
        AnniversaryInsights.nextMilestone(for: presentation.occurrence)
    }

    private var upcomingMilestones: [ScheduledOccurrence] {
        guard presentation.record.recurrence.unit != nil,
            let next = presentation.occurrence.next,
            let start = Calendar.current.date(byAdding: .day, value: 1, to: next),
            let end = Calendar.current.date(byAdding: .year, value: 10, to: start)
        else { return [] }
        return
            (try? OccurrenceCalculator().occurrences(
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
        let date =
            Calendar.current.date(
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
