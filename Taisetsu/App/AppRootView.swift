import SwiftUI
import TaisetsuCore

struct AppRootView: View {
    private enum AppSection: String, CaseIterable, Identifiable {
        case home
        case calendar
        case settings

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .home: "Home"
            case .calendar: "Calendar"
            case .settings: "Settings"
            }
        }

        var systemImage: String {
            switch self {
            case .home: "house"
            case .calendar: "calendar"
            case .settings: "gearshape"
            }
        }
    }

    /// Scenes at least this wide open with the app-level sidebar; narrower regular-width scenes
    /// (iPhone Duo's inner display, large iPhones in landscape) keep the tab bar so the content
    /// column is not squeezed between the sidebar and Home's own list–detail split.
    private static let sidebarDefaultMinimumWidth: CGFloat = 1_100

    @Environment(\.scenePhase) private var scenePhase
    let dependencies: AppDependencies
    @State private var selectedSection: AppSection
    @State private var requestedAnniversaryID: UUID?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        #if DEBUG
            let initialSection =
                AppStoreScreenshotData.initialSection(in: CommandLine.arguments)
                .flatMap(AppSection.init(rawValue:)) ?? .home
        #else
            let initialSection = AppSection.home
        #endif
        _selectedSection = State(initialValue: initialSection)
    }

    var body: some View {
        // One container for every size class: opening or closing iPhone Duo, rotating, or
        // resizing a window must not rebuild the features and drop their navigation and sheets.
        GeometryReader { proxy in
            TabView(selection: $selectedSection) {
                ForEach(AppSection.allCases) { section in
                    Tab(section.title, systemImage: section.systemImage, value: section) {
                        destination(for: section)
                    }
                }
            }
            .tabViewStyle(.sidebarAdaptable)
            .defaultAdaptableTabBarPlacement(
                proxy.size.width >= Self.sidebarDefaultMinimumWidth ? .sidebar : .tabBar
            )
        }
        .onOpenURL { url in
            guard let id = AnniversaryDeepLink.anniversaryID(from: url) else { return }
            selectedSection = .home
            requestedAnniversaryID = id
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            #if DEBUG
                guard !CommandLine.arguments.contains("-app-store-screenshots") else { return }
            #endif
            await dependencies.reconciliationCoordinator.reconcile()
        }
    }

    @ViewBuilder
    private func destination(for section: AppSection) -> some View {
        switch section {
        case .home:
            HomeView(
                repository: dependencies.repository,
                reconciliationCoordinator: dependencies.reconciliationCoordinator,
                requestedAnniversaryID: $requestedAnniversaryID
            )
        case .calendar:
            CalendarView(
                repository: dependencies.repository,
                reconciliationCoordinator: dependencies.reconciliationCoordinator
            )
        case .settings:
            SettingsView(
                repository: dependencies.repository,
                reconciliationCoordinator: dependencies.reconciliationCoordinator
            )
        }
    }
}
