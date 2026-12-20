import Foundation
import TaisetsuCore

enum AnniversaryFormatters {
    static func date(
        _ value: Date,
        isAllDay: Bool,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        var style =
            isAllDay
            ? Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)
            : Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
        style.timeZone = timeZone
        return value.formatted(style)
    }

    static func lunarMonthDay(
        _ value: Date,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        var calendar = Calendar(identifier: .chinese)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.month, .day], from: value)
        guard let month = components.month, let day = components.day else { return "" }
        let key =
            components.isLeapMonth == true
            ? "Leap lunar month %lld, day %lld"
            : "Lunar month %lld, day %lld"
        return AppLocalization.format(key, month, day, locale: locale)
    }

    static func dateWithLunar(
        _ value: Date,
        isAllDay: Bool,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let gregorian = date(value, isAllDay: isAllDay, locale: locale, timeZone: timeZone)
        let lunar = lunarMonthDay(value, locale: locale, timeZone: timeZone)
        return "\(gregorian) · \(lunar)"
    }

    static func relative(
        _ occurrence: Occurrence,
        mode: DisplayMode,
        now: Date = .now,
        locale: Locale = .current,
        calendar: Calendar = .current
    ) -> String {
        switch mode {
        case .countUp:
            return relativeDayText(
                days: -dayDistance(from: occurrence.original, to: now, calendar: calendar),
                locale: locale
            )
        case .countdown, .both:
            guard let next = occurrence.next else {
                return relativeDayText(
                    days: -dayDistance(from: occurrence.original, to: now, calendar: calendar),
                    locale: locale
                )
            }
            return relativeDayText(
                days: max(0, dayDistance(from: now, to: next, calendar: calendar)),
                locale: locale
            )
        }
    }

    static func recurrence(_ rule: RecurrenceRule, locale: Locale = .current) -> String {
        guard let unit = rule.unit else { return AppLocalization.string("Does not repeat", locale: locale) }
        var components = DateComponents()
        switch unit {
        case .day: components.day = rule.interval
        case .week: components.weekOfYear = rule.interval
        case .month: components.month = rule.interval
        case .year: components.year = rule.interval
        }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = allowedUnit(for: unit)
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 1
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        formatter.calendar = calendar
        let interval = formatter.string(from: components) ?? String(rule.interval)
        return AppLocalization.format("Every %@", interval, locale: locale)
    }

    static func relativeDays(_ days: Int, locale: Locale = .current) -> String {
        relativeDayText(days: days, locale: locale)
    }

    static func reminderOffset(_ minutes: Int, locale: Locale = .current) -> String {
        guard minutes != 0 else { return AppLocalization.string("At Event Time", locale: locale) }
        let magnitude = abs(minutes)
        if magnitude == 10_080 {
            return AppLocalization.string("1 Week Before", locale: locale)
        }
        var components = DateComponents()
        let unit: NSCalendar.Unit
        if magnitude.isMultiple(of: 10_080) {
            components.weekOfYear = magnitude / 10_080
            unit = .weekOfYear
        } else if magnitude.isMultiple(of: 1_440) {
            components.day = magnitude / 1_440
            unit = .day
        } else if magnitude.isMultiple(of: 60) {
            components.hour = magnitude / 60
            unit = .hour
        } else {
            components.minute = magnitude
            unit = .minute
        }
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = unit
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 1
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        formatter.calendar = calendar
        let interval = formatter.string(from: components) ?? String(magnitude)
        return AppLocalization.format("%@ before", interval, locale: locale)
    }

    private static func relativeDayText(days: Int, locale: Locale) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.dateTimeStyle = .numeric
        formatter.unitsStyle = .full
        return formatter.localizedString(from: DateComponents(day: days))
    }

    private static func dayDistance(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: start),
            to: calendar.startOfDay(for: end)
        ).day ?? 0
    }

    private static func allowedUnit(for unit: RecurrenceRule.Unit) -> NSCalendar.Unit {
        switch unit {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

struct AnniversaryMilestone: Equatable, Sendable {
    let dayNumber: Int
    let date: Date
    let remainingDays: Int
    let progress: Double
}

struct AnniversaryTimeBreakdown: Equatable, Sendable {
    let years: Int
    let months: Int
    let days: Int
}

enum AnniversaryInsights {
    private static let milestoneLadder = [
        100, 200, 300, 365, 500, 1_000, 1_500, 2_000, 3_000, 5_000, 10_000,
    ]
    private static let chineseMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月",
    ]
    private static let chineseDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十",
    ]

    /// Returns progress (0...1) through the current recurrence cycle when both surrounding
    /// occurrences exist.
    static func cycleProgress(
        for occurrence: Occurrence,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Double? {
        guard let previous = occurrence.previous,
            let next = occurrence.next
        else { return nil }
        let start = calendar.startOfDay(for: previous)
        let end = calendar.startOfDay(for: next)
        let today = calendar.startOfDay(for: now)
        let total = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        guard total > 0 else { return nil }
        let elapsed = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        return min(max(Double(elapsed) / Double(total), 0), 1)
    }

    static func breakdown(
        for occurrence: Occurrence,
        mode: DisplayMode,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> AnniversaryTimeBreakdown {
        let today = calendar.startOfDay(for: now)
        let start: Date
        let end: Date
        switch mode {
        case .countUp:
            start = calendar.startOfDay(for: occurrence.original)
            end = today
        case .countdown, .both:
            if let next = occurrence.next {
                start = today
                end = calendar.startOfDay(for: next)
            } else {
                start = calendar.startOfDay(for: occurrence.original)
                end = today
            }
        }
        guard end >= start else {
            return AnniversaryTimeBreakdown(years: 0, months: 0, days: 0)
        }
        let comps = calendar.dateComponents([.year, .month, .day], from: start, to: end)
        return AnniversaryTimeBreakdown(
            years: max(0, comps.year ?? 0),
            months: max(0, comps.month ?? 0),
            days: max(0, comps.day ?? 0)
        )
    }

    /// Computes the next round-number day milestone (100th, 500th, 1,000th day, etc.) for dates
    /// whose original anchor has already occurred.
    static func nextMilestone(
        for occurrence: Occurrence,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> AnniversaryMilestone? {
        let origin = calendar.startOfDay(for: occurrence.original)
        let today = calendar.startOfDay(for: now)
        let elapsed = calendar.dateComponents([.day], from: origin, to: today).day ?? -1
        guard elapsed >= 0 else { return nil }

        let target: Int
        if let step = milestoneLadder.first(where: { $0 > elapsed }) {
            target = step
        } else {
            target = ((elapsed / 5_000) + 1) * 5_000
        }
        guard let date = calendar.date(byAdding: .day, value: target, to: origin) else {
            return nil
        }
        return AnniversaryMilestone(
            dayNumber: target,
            date: date,
            remainingDays: target - elapsed,
            progress: min(max(Double(elapsed) / Double(target), 0), 1)
        )
    }

    /// Short Chinese lunar cell label (e.g. "十月" on day 1, "廿七" otherwise) when viewing in a
    /// Chinese locale.
    static func shortChineseLunarDay(
        for date: Date,
        locale: Locale,
        timeZone: TimeZone = .current
    ) -> String? {
        guard locale.language.languageCode?.identifier == "zh" else { return nil }
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = timeZone
        let comps = lunar.dateComponents([.month, .day, .isLeapMonth], from: date)
        guard let month = comps.month, let day = comps.day else { return nil }
        if day == 1, (1...12).contains(month) {
            let prefix = comps.isLeapMonth == true ? "闰" : ""
            return prefix + chineseMonths[month - 1]
        }
        if (1...30).contains(day) {
            return chineseDays[day - 1]
        }
        return nil
    }
}
