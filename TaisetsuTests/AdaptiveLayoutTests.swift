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
}
