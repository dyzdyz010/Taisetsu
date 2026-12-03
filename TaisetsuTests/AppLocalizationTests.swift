import Foundation
import Testing

@testable import Taisetsu
@testable import TaisetsuCore

struct AppLocalizationTests {
    @Test func relativeAndRecurrenceCopyFollowTheRequestedLocale() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = date("2026-08-03T12:00:00Z")
        let next = date("2026-08-05T12:00:00Z")
        let occurrence = Occurrence(
            original: now,
            previous: nil,
            next: next,
            elapsed: nil,
            remaining: DateComponents(day: 2),
            state: .upcoming
        )

        #expect(
            AnniversaryFormatters.relative(
                occurrence,
                mode: .countdown,
                now: now,
                locale: Locale(identifier: "en_US"),
                calendar: calendar
            ) == "in 2 days"
        )
        #expect(
            AnniversaryFormatters.relative(
                occurrence,
                mode: .countdown,
                now: now,
                locale: Locale(identifier: "zh_Hans_CN"),
                calendar: calendar
            ) == "2天后"
        )
        #expect(
            AnniversaryFormatters.recurrence(
                RecurrenceRule(unit: .month, interval: 2),
                locale: Locale(identifier: "en_US")
            ) == "Every 2 months"
        )
        #expect(
            AnniversaryFormatters.recurrence(
                RecurrenceRule(unit: .month, interval: 2),
                locale: Locale(identifier: "zh_Hans_CN")
            ) == "每2个月"
        )
    }

    @Test func dateWheelOrderFollowsLocaleDateOrder() {
        #expect(DateWheelComponent.ordered(for: Locale(identifier: "en_US")) == [.month, .day, .year])
        #expect(DateWheelComponent.ordered(for: Locale(identifier: "zh_CN")) == [.year, .month, .day])
    }

    @Test func weekdaySymbolsRotateToTheCalendarsFirstWeekday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 2

        let symbols = LocalizedCalendarLayout.weekdaySymbols(for: calendar)

        #expect(symbols.count == 7)
        #expect(symbols.first == "M")
        #expect(symbols.last == "S")
    }

    @Test func calendarSyncCopyResolvesInEverySupportedLocale() {
        let cases = [
            ("en_US", "Calendar Sync", "Enabled"),
            ("zh_Hans_CN", "日历同步", "已启用"),
            ("zh_Hant_TW", "行事曆同步", "已啟用"),
            ("nb_NO", "Kalendersynkronisering", "Aktivert"),
            ("de_DE", "Kalendersynchronisierung", "Aktiviert"),
        ]

        for (identifier, title, status) in cases {
            let locale = Locale(identifier: identifier)
            #expect(AppLocalization.string("Calendar Sync", locale: locale) == title)
            #expect(AppLocalization.string("Enabled", locale: locale) == status)
        }
    }

    @Test func duoAdaptationCopyResolvesInEverySupportedLocale() {
        let cases = [
            ("en_US", "Today", "Upcoming Dates", "Preview"),
            ("zh_Hans_CN", "今天", "未来日期", "预览"),
            ("zh_Hant_TW", "今天", "未來日期", "預覽"),
            ("nb_NO", "I dag", "Kommende datoer", "Forhåndsvisning"),
            ("de_DE", "Heute", "Kommende Termine", "Vorschau"),
        ]

        for (identifier, today, upcoming, preview) in cases {
            let locale = Locale(identifier: identifier)
            #expect(AppLocalization.string("Today", locale: locale) == today)
            #expect(AppLocalization.string("Upcoming Dates", locale: locale) == upcoming)
            #expect(AppLocalization.string("Preview", locale: locale) == preview)
        }

        let editorialCases = [
            ("en_US", "Focus", "Cycle", "Time Breakdown", "Next Upcoming"),
            ("zh_Hans_CN", "专注", "周期", "时间刻度", "下月预告"),
            ("zh_Hant_TW", "專注", "週期", "時間刻度", "下月預告"),
            ("nb_NO", "Fokus", "Syklus", "Tidsinndeling", "Neste kommende"),
            ("de_DE", "Fokus", "Zyklus", "Zeitaufschlüsselung", "Nächstes Ereignis"),
        ]

        for (identifier, focus, cycle, breakdown, nextUp) in editorialCases {
            let locale = Locale(identifier: identifier)
            #expect(AppLocalization.string("Focus", locale: locale) == focus)
            #expect(AppLocalization.string("Cycle", locale: locale) == cycle)
            #expect(AppLocalization.string("Time Breakdown", locale: locale) == breakdown)
            #expect(AppLocalization.string("Next Upcoming", locale: locale) == nextUp)
        }
    }

    @Test func unsupportedLocalesFallBackToEnglish() {
        #expect(
            AppLocalization.string("Calendar Sync", locale: Locale(identifier: "fr_FR"))
                == "Calendar Sync"
        )
    }

    @Test func syncHorizonUsesLocaleAwareYearUnits() {
        #expect(AppLocalization.yearDuration(2, locale: Locale(identifier: "en_US")) == "2 years")
        #expect(AppLocalization.yearDuration(2, locale: Locale(identifier: "zh_Hans_CN")) == "2年")
        #expect(AppLocalization.yearDuration(2, locale: Locale(identifier: "zh_Hant_TW")) == "2年")
        #expect(AppLocalization.yearDuration(2, locale: Locale(identifier: "nb_NO")) == "2 år")
        #expect(AppLocalization.yearDuration(2, locale: Locale(identifier: "de_DE")) == "2 Jahre")
    }

    @Test func lunarDatesExposeTheirCalendarMeaningInEnglishAndChinese() {
        let shanghai = TimeZone(identifier: "Asia/Shanghai")!
        let ordinary = date("2026-09-13T16:00:00Z")
        let leap = date("2034-01-18T16:00:00Z")

        #expect(
            AnniversaryFormatters.lunarMonthDay(
                ordinary,
                locale: Locale(identifier: "en_US"),
                timeZone: shanghai
            ) == "Lunar month 8, day 4"
        )
        #expect(
            AnniversaryFormatters.lunarMonthDay(
                ordinary,
                locale: Locale(identifier: "zh_Hans_CN"),
                timeZone: shanghai
            ) == "农历8月4日"
        )
        #expect(
            AnniversaryFormatters.dateWithLunar(
                ordinary,
                isAllDay: true,
                locale: Locale(identifier: "en_US"),
                timeZone: shanghai
            ) == "Sep 14, 2026 · Lunar month 8, day 4"
        )
        #expect(
            AnniversaryFormatters.lunarMonthDay(
                leap,
                locale: Locale(identifier: "zh_Hans_CN"),
                timeZone: shanghai
            ) == "农历闰11月29日"
        )
    }

    private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
}
