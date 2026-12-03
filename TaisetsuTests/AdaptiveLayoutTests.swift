import SwiftUI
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
}
