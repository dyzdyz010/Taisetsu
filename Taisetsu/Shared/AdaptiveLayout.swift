import SwiftUI

enum TaisetsuAdaptiveLayout {
    enum ContentComposition: Equatable {
        case singleColumn
        case twoColumns
    }

    static let dashboardMaxWidth: CGFloat = 1_040
    static let formMaxWidth: CGFloat = 760
    static let editorMaxWidth: CGFloat = 760
    static let sideBySideMinimumWidth: CGFloat = 640
    static let columnSpacing: CGFloat = 28

    /// Two equal columns only when the content area is landscape-shaped and regular width. Equal
    /// columns keep their boundary on iPhone Duo's fold when the device is open in landscape.
    static func contentComposition(
        availableSize: CGSize,
        horizontalSizeClass: UserInterfaceSizeClass?
    ) -> ContentComposition {
        guard horizontalSizeClass == .regular,
            availableSize.width >= sideBySideMinimumWidth,
            availableSize.width > availableSize.height
        else {
            return .singleColumn
        }
        return .twoColumns
    }

    static func horizontalPadding(horizontalSizeClass: UserInterfaceSizeClass?) -> CGFloat {
        horizontalSizeClass == .regular ? 24 : 16
    }
}

/// Defers to page sizing on regular width and automatic sizing on compact width without
/// changing the presented view's identity, so a sheet survives iPhone Duo opening or closing.
struct TaisetsuAdaptiveSheetSizing: PresentationSizing {
    var horizontalSizeClass: UserInterfaceSizeClass?

    func proposedSize(
        for root: PresentationSizingRoot,
        context: PresentationSizingContext
    ) -> ProposedViewSize {
        if horizontalSizeClass == .regular {
            PagePresentationSizing.page.proposedSize(for: root, context: context)
        } else {
            AutomaticPresentationSizing.automatic.proposedSize(for: root, context: context)
        }
    }
}

extension View {
    func taisetsuReadableForm(maxWidth: CGFloat = TaisetsuAdaptiveLayout.formMaxWidth) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}
