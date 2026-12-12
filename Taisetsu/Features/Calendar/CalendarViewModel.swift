import Foundation
import Observation
import TaisetsuCore

@MainActor
@Observable
final class CalendarViewModel {
    typealias Build =
        @Sendable (
            [AnniversaryRecord], Date, Calendar, TimeZone
        ) async throws -> CalendarMonthSnapshot

    private let repository: AnniversaryRepository
    private let build: Build
    private var requestID: UUID?

    private(set) var displayedMonth: Date
    private(set) var snapshot: CalendarMonthSnapshot?
    private(set) var nextMonthPreview: AnniversaryPresentation?

    init(
        repository: AnniversaryRepository,
        displayedMonth: Date = Calendar.current.startOfDay(for: .now),
        build: @escaping Build = { records, month, calendar, timeZone in
            let task = Task.detached(priority: .userInitiated) {
                try CalendarMonthBuilder().make(
                    records: records,
                    month: month,
                    calendar: calendar,
                    timeZone: timeZone
                )
            }
            return try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
        }
    ) {
        self.repository = repository
        self.displayedMonth = displayedMonth
        self.build = build
    }

    func moveMonth(_ value: Int, calendar: Calendar) {
        displayedMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth)!
    }

    func jumpToToday(calendar: Calendar, now: Date = .now) {
        displayedMonth = calendar.startOfDay(for: now)
    }

    func jumpToMonth(containing date: Date, calendar: Calendar) {
        displayedMonth = calendar.startOfDay(for: date)
    }

    func refresh(calendar: Calendar, timeZone: TimeZone) async {
        let requestedMonth = displayedMonth
        let currentRequestID = UUID()
        requestID = currentRequestID
        let records = repository.fetch()

        do {
            let result = try await build(records, requestedMonth, calendar, timeZone)
            let upcomingAfterMonth = Self.findNextUpcomingEvent(
                after: requestedMonth,
                records: records,
                calendar: calendar,
                timeZone: timeZone
            )
            guard
                requestID == currentRequestID,
                calendar.isDate(displayedMonth, equalTo: requestedMonth, toGranularity: .month)
            else { return }
            snapshot = result
            nextMonthPreview = upcomingAfterMonth
        } catch {
            return
        }
    }

    private static func findNextUpcomingEvent(
        after month: Date,
        records: [AnniversaryRecord],
        calendar: Calendar,
        timeZone: TimeZone
    ) -> AnniversaryPresentation? {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return nil }
        let searchStart = interval.end
        let calculator = OccurrenceCalculator()
        var best: AnniversaryPresentation?
        for record in records {
            guard
                let occurrence = try? calculator.calculate(
                    for: record,
                    relativeTo: searchStart,
                    timeZone: timeZone
                ),
                let next = occurrence.next
            else { continue }
            let candidate = AnniversaryPresentation(record: record, occurrence: occurrence)
            if let currentBest = best, let currentDate = currentBest.occurrence.next {
                if next < currentDate { best = candidate }
            } else {
                best = candidate
            }
        }
        return best
    }

    func currentSnapshot(calendar: Calendar) -> CalendarMonthSnapshot? {
        guard let snapshot,
            calendar.isDate(snapshot.month, equalTo: displayedMonth, toGranularity: .month)
        else { return nil }
        return snapshot
    }
}
