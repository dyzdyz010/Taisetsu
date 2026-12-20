import SwiftUI

enum TaisetsuHingeState: Equatable, Sendable {
    case closed
    case partiallyOpen
    case fullyOpen
}

enum TaisetsuFoldPosture: Equatable, Sendable {
    case standard
    case flatOpen
    case book(angleDegrees: Double)
    case tabletop(angleDegrees: Double)

    var isTabletop: Bool {
        if case .tabletop = self { return true }
        return false
    }

    var isBook: Bool {
        if case .book = self { return true }
        return false
    }

    var angleDegrees: Double? {
        switch self {
        case .standard: nil
        case .flatOpen: 180
        case .book(let angle), .tabletop(let angle): angle
        }
    }
}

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
    static let tabletopAngleRange: ClosedRange<Double> = 45...165

    /// Two equal columns only when the content area is landscape-shaped and regular width. Equal
    /// columns keep their boundary near iPhone Duo's fold when the device is open in landscape.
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

    /// Maps physical hinge telemetry and active division geometry into a semantic posture without
    /// inspecting device model identifiers or interface orientation.
    static func foldPosture(
        hingeState: TaisetsuHingeState?,
        angleDegrees: Double?,
        activeDivisionFrame: CGRect?
    ) -> TaisetsuFoldPosture {
        guard let hingeState else { return .standard }
        switch hingeState {
        case .closed:
            return .standard
        case .fullyOpen:
            return .flatOpen
        case .partiallyOpen:
            let angle = angleDegrees ?? 110
            guard let division = activeDivisionFrame,
                division.width > 0 || division.height > 0,
                tabletopAngleRange.contains(angle)
            else {
                return .flatOpen
            }
            if division.width > division.height {
                return .tabletop(angleDegrees: angle)
            }
            return .book(angleDegrees: angle)
        }
    }

    /// Computes minimal extra edge insets needed to keep custom full-bleed content clear of
    /// hardware occlusion regions (such as the inner camera cutout).
    static func occlusionClearanceInsets(
        occlusionFrames: [CGRect],
        in containerSize: CGSize
    ) -> EdgeInsets {
        guard containerSize.width > 0, containerSize.height > 0 else { return EdgeInsets() }
        var top: CGFloat = 0
        var leading: CGFloat = 0
        var bottom: CGFloat = 0
        var trailing: CGFloat = 0

        for frame in occlusionFrames where !frame.isEmpty {
            let touchesTop = frame.minY <= containerSize.height * 0.2
            let touchesBottom = frame.maxY >= containerSize.height * 0.8
            let touchesLeading = frame.minX <= containerSize.width * 0.15
            let touchesTrailing = frame.maxX >= containerSize.width * 0.85

            if touchesTop && !touchesBottom {
                top = max(top, frame.maxY)
            } else if touchesBottom && !touchesTop {
                bottom = max(bottom, containerSize.height - frame.minY)
            } else if touchesLeading && !touchesTrailing {
                leading = max(leading, frame.maxX)
            } else if touchesTrailing && !touchesLeading {
                trailing = max(trailing, containerSize.width - frame.minX)
            }
        }

        return EdgeInsets(top: top, leading: leading, bottom: bottom, trailing: trailing)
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

/// Fold-aware split arrangement backed by iOS 27.1 `ArrangementView` when available, falling back
/// to `TaisetsuAdaptiveLayout.contentComposition` on earlier iOS releases.
struct TaisetsuSplitArrangement<Primary: View, Secondary: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let axes: Axis.Set
    let primaryHorizontalRatio: CGFloat?
    let primaryVerticalRatio: CGFloat?
    @ViewBuilder let primary: () -> Primary
    @ViewBuilder let secondary: () -> Secondary

    init(
        axes: Axis.Set = [.horizontal, .vertical],
        primaryHorizontalRatio: CGFloat? = nil,
        primaryVerticalRatio: CGFloat? = nil,
        @ViewBuilder primary: @escaping () -> Primary,
        @ViewBuilder secondary: @escaping () -> Secondary
    ) {
        self.axes = axes
        self.primaryHorizontalRatio = primaryHorizontalRatio
        self.primaryVerticalRatio = primaryVerticalRatio
        self.primary = primary
        self.secondary = secondary
    }

    var body: some View {
        #if compiler(>=6.4)
            if #available(iOS 27.1, *) {
                ArrangementView {
                    primary()
                        .splitArrangementLayoutRatio(
                            idealHorizontal: primaryHorizontalRatio,
                            idealVertical: primaryVerticalRatio
                        )
                } secondary: {
                    secondary()
                }
                .arrangementViewStyle(.split.axes(axes))
            } else {
                fallbackBody
            }
        #else
            fallbackBody
        #endif
    }

    private var fallbackBody: some View {
        GeometryReader { proxy in
            let composition = TaisetsuAdaptiveLayout.contentComposition(
                availableSize: proxy.size,
                horizontalSizeClass: horizontalSizeClass
            )
            if composition == .twoColumns && axes.contains(.horizontal) {
                HStack(alignment: .top, spacing: TaisetsuAdaptiveLayout.columnSpacing) {
                    primary().frame(maxWidth: .infinity, maxHeight: .infinity)
                    secondary().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 16) {
                    primary()
                    secondary()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }
}

private struct TaisetsuFoldPostureModifier: ViewModifier {
    @Binding var posture: TaisetsuFoldPosture
    @State private var hingeState: TaisetsuHingeState?
    @State private var angleDegrees: Double?
    @State private var activeDivisionFrame: CGRect?

    func body(content: Content) -> some View {
        #if compiler(>=6.4)
            if #available(iOS 27.1, *) {
                content
                    .background {
                        GeometryReader { proxy in
                            let division = proxy.reservedRegions(kind: .division)
                                .first(where: \.isActive)?.frame
                            Color.clear
                                .onAppear { updateDivision(division) }
                                .onChange(of: division) { _, newValue in
                                    updateDivision(newValue)
                                }
                        }
                    }
                    .onHingeChange { _, newContext in
                        guard let hinge = newContext.hinge else {
                            hingeState = nil
                            angleDegrees = nil
                            recompute()
                            return
                        }
                        hingeState = mappedState(hinge.status)
                        angleDegrees = hinge.angle.degrees
                        recompute()
                    }
            } else {
                content
            }
        #else
            content
        #endif
    }

    #if compiler(>=6.4)
        @available(iOS 27.1, *)
        private func mappedState(_ status: DeviceHinge.Status) -> TaisetsuHingeState {
            if status == .closed { return .closed }
            if status == .partiallyOpen { return .partiallyOpen }
            return .fullyOpen
        }
    #endif

    private func updateDivision(_ frame: CGRect?) {
        activeDivisionFrame = frame
        recompute()
    }

    private func recompute() {
        let next = TaisetsuAdaptiveLayout.foldPosture(
            hingeState: hingeState,
            angleDegrees: angleDegrees,
            activeDivisionFrame: activeDivisionFrame
        )
        if next != posture {
            posture = next
        }
    }
}

private struct TaisetsuOcclusionClearanceModifier: ViewModifier {
    @State private var insets = EdgeInsets()

    func body(content: Content) -> some View {
        #if compiler(>=6.4)
            if #available(iOS 27.1, *) {
                content
                    .padding(insets)
                    .background {
                        GeometryReader { proxy in
                            let frames = proxy.reservedRegions(kind: .occlusion)
                                .filter(\.isActive)
                                .map(\.frame)
                            let computed = TaisetsuAdaptiveLayout.occlusionClearanceInsets(
                                occlusionFrames: frames,
                                in: proxy.size
                            )
                            Color.clear
                                .onAppear { insets = computed }
                                .onChange(of: frames) { _, newFrames in
                                    insets = TaisetsuAdaptiveLayout.occlusionClearanceInsets(
                                        occlusionFrames: newFrames,
                                        in: proxy.size
                                    )
                                }
                        }
                    }
            } else {
                content
            }
        #else
            content
        #endif
    }
}

extension View {
    func taisetsuReadableForm(maxWidth: CGFloat = TaisetsuAdaptiveLayout.formMaxWidth) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    /// Keeps lightweight single- or dual-action sheets from sacrificing horizontal width to a
    /// vertical bar on iPhone Duo's compact outer display.
    @ViewBuilder
    func taisetsuCompactSheetToolbar() -> some View {
        #if compiler(>=6.4)
            if #available(iOS 27.1, *) {
                toolbarVerticalBehavior(.disabled)
            } else {
                self
            }
        #else
            self
        #endif
    }

    func taisetsuObserveFoldPosture(_ posture: Binding<TaisetsuFoldPosture>) -> some View {
        modifier(TaisetsuFoldPostureModifier(posture: posture))
    }

    func taisetsuClearOfHardwareOcclusions() -> some View {
        modifier(TaisetsuOcclusionClearanceModifier())
    }
}
