import SwiftUI
import TaisetsuCore
import Testing

@testable import Taisetsu

struct AdaptiveLayoutTests {
    @Test func regularWidthUsesTwoColumnsOnlyWhenContentIsWideAndLandscapeShaped() {
        #expect(
            TaisetsuAdaptiveLayout.contentComposition(
                availableSize: CGSize(width: 639, height: 400),
                horizontalSizeClass: .regular
            ) == .singleColumn
        )
        #expect(
            TaisetsuAdaptiveLayout.contentComposition(
                availableSize: CGSize(width: 820, height: 560),
                horizontalSizeClass: .regular
            ) == .twoColumns
        )
        #expect(
            TaisetsuAdaptiveLayout.contentComposition(
                availableSize: CGSize(width: 820, height: 1_100),
                horizontalSizeClass: .regular
            ) == .singleColumn
        )
    }

    @Test func compactAndUnspecifiedWidthsStaySingleColumn() {
        #expect(
            TaisetsuAdaptiveLayout.contentComposition(
                availableSize: CGSize(width: 1_200, height: 600),
                horizontalSizeClass: .compact
            ) == .singleColumn
        )
        #expect(
            TaisetsuAdaptiveLayout.contentComposition(
                availableSize: CGSize(width: 1_200, height: 600),
                horizontalSizeClass: nil
            ) == .singleColumn
        )
    }

    @Test func foldPostureClassifiesTabletopAndBookFromDivisionGeometryAndAngle() {
        let horizontalCrease = CGRect(x: 0, y: 390, width: 720, height: 12)
        let verticalCrease = CGRect(x: 360, y: 0, width: 12, height: 720)

        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .partiallyOpen,
                angleDegrees: 105,
                activeDivisionFrame: horizontalCrease
            ) == .tabletop(angleDegrees: 105)
        )
        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .partiallyOpen,
                angleDegrees: 120,
                activeDivisionFrame: verticalCrease
            ) == .book(angleDegrees: 120)
        )
        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .fullyOpen,
                angleDegrees: 180,
                activeDivisionFrame: nil
            ) == .flatOpen
        )
        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .closed,
                angleDegrees: 0,
                activeDivisionFrame: nil
            ) == .standard
        )
        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: nil,
                angleDegrees: nil,
                activeDivisionFrame: nil
            ) == .standard
        )
    }

    @Test func extremePartialAnglesDoNotTriggerTabletopFlipStand() {
        let horizontalCrease = CGRect(x: 0, y: 390, width: 720, height: 12)

        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .partiallyOpen,
                angleDegrees: 30,
                activeDivisionFrame: horizontalCrease
            ) == .flatOpen
        )
        #expect(
            TaisetsuAdaptiveLayout.foldPosture(
                hingeState: .partiallyOpen,
                angleDegrees: 172,
                activeDivisionFrame: horizontalCrease
            ) == .flatOpen
        )
    }

    @Test func occlusionClearanceInsetsAvoidTopAndSideCameraCutouts() {
        let container = CGSize(width: 720, height: 400)
        let topCutout = CGRect(x: 560, y: 8, width: 24, height: 24)
        let trailingCutout = CGRect(x: 688, y: 180, width: 24, height: 24)

        let topInsets = TaisetsuAdaptiveLayout.occlusionClearanceInsets(
            occlusionFrames: [topCutout],
            in: container
        )
        #expect(topInsets.top == 32)
        #expect(topInsets.leading == 0)
        #expect(topInsets.trailing == 0)

        let sideInsets = TaisetsuAdaptiveLayout.occlusionClearanceInsets(
            occlusionFrames: [trailingCutout],
            in: container
        )
        #expect(sideInsets.trailing == 32)
        #expect(sideInsets.top == 0)
    }

    @Test func insightsComputeCycleProgressBreakdownAndRoundMilestones() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let original = calendar.date(from: DateComponents(year: 2024, month: 9, day: 18))!
        let previous = calendar.date(from: DateComponents(year: 2026, month: 9, day: 18))!
        let next = calendar.date(from: DateComponents(year: 2027, month: 9, day: 18))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3))!

        let occurrence = Occurrence(
            original: original,
            previous: previous,
            next: next,
            elapsed: nil,
            remaining: nil,
            state: .upcoming
        )

        let progress = try #require(
            AnniversaryInsights.cycleProgress(for: occurrence, now: now, calendar: calendar)
        )
        #expect(progress > 0.20 && progress < 0.22)

        let breakdown = AnniversaryInsights.breakdown(
            for: occurrence,
            mode: .countdown,
            now: now,
            calendar: calendar
        )
        #expect(breakdown == AnniversaryTimeBreakdown(years: 0, months: 9, days: 15))

        let milestone = try #require(
            AnniversaryInsights.nextMilestone(for: occurrence, now: now, calendar: calendar)
        )
        #expect(milestone.dayNumber == 1_000)
        #expect(milestone.remainingDays == 194)
        #expect(milestone.progress > 0.80 && milestone.progress < 0.81)
    }

    @Test func shortChineseLunarDayOnlyAppearsInChineseLocales() {
        let shanghai = TimeZone(identifier: "Asia/Shanghai")!
        let date = ISO8601DateFormatter().date(from: "2026-09-14T04:00:00Z")!

        #expect(
            AnniversaryInsights.shortChineseLunarDay(
                for: date,
                locale: Locale(identifier: "zh_Hans_CN"),
                timeZone: shanghai
            ) == "初四"
        )
        #expect(
            AnniversaryInsights.shortChineseLunarDay(
                for: date,
                locale: Locale(identifier: "en_US"),
                timeZone: shanghai
            ) == nil
        )
    }
}
